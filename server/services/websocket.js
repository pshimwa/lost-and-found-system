const { WebSocketServer } = require('ws');
const jwt = require('jsonwebtoken');
const db = require('../config/database');

const JWT_SECRET = process.env.JWT_SECRET || 'dev_only_change_me';

// caseId -> Set of WebSocket connections
const caseRooms = new Map();

function addToRoom(caseId, ws) {
  if (!caseRooms.has(caseId)) {
    caseRooms.set(caseId, new Set());
  }
  caseRooms.get(caseId).add(ws);
}

function removeFromRoom(caseId, ws) {
  const room = caseRooms.get(caseId);
  if (room) {
    room.delete(ws);
    if (room.size === 0) {
      caseRooms.delete(caseId);
    }
  }
}

function broadcastToRoom(caseId, message, excludeWs = null) {
  const room = caseRooms.get(caseId);
  if (!room) return;
  const payload = JSON.stringify(message);
  for (const client of room) {
    if (client !== excludeWs && client.readyState === 1 /* OPEN */) {
      client.send(payload);
    }
  }
}

function broadcastToCase(caseId, message) {
  broadcastToRoom(Number(caseId), message);
}

function verifyToken(token) {
  try {
    return jwt.verify(token, JWT_SECRET);
  } catch (_) {
    return null;
  }
}

function initWebSocket(server) {
  const wss = new WebSocketServer({ server, path: '/ws/chat' });

  wss.on('connection', async (ws, req) => {
    // Parse token from query string: /ws/chat?token=xxx&caseId=yyy
    const urlParams = new URL(req.url, 'http://localhost');
    const token = urlParams.searchParams.get('token');
    const caseId = Number(urlParams.searchParams.get('caseId'));

    if (!token || !caseId) {
      ws.close(4001, 'Missing token or caseId');
      return;
    }

    const payload = verifyToken(token);
    if (!payload) {
      ws.close(4003, 'Invalid or expired token');
      return;
    }

    // Check case exists
    const caseRow = await db('found_cases').where({ id: caseId }).whereNull('deleted_at').first();
    if (!caseRow) {
      ws.close(4004, 'Case not found');
      return;
    }

    const user = {
      id: payload.sub,
      role: payload.role,
      full_name: payload.full_name,
      phone: payload.phone
    };

    ws._user = user;
    ws._caseId = caseId;
    addToRoom(caseId, ws);

    // Send recent messages on join
    try {
      const recent = await db('chat_messages as cm')
        .leftJoin('client_users as cu', 'cu.id', 'cm.sender_client_id')
        .leftJoin('users as u', 'u.id', 'cm.sender_staff_id')
        .where('cm.case_id', caseId)
        .select(
          'cm.id',
          'cm.case_id',
          'cm.sender_client_id',
          'cm.sender_staff_id',
          'cm.sender_type',
          'cm.message_text',
          'cm.image_path',
          'cm.location_lat',
          'cm.location_lng',
          'cm.location_label',
          'cm.created_at',
          db.raw(`
            CASE
              WHEN cm.sender_type = 'CLIENT' THEN cu.full_name
              WHEN cm.sender_type IN ('STAFF', 'ADMIN', 'SUPERVISOR') THEN u.full_name
              ELSE cm.sender_type
            END as sender_name
          `)
        )
        .orderBy('cm.created_at', 'desc')
        .limit(50);
      ws.send(JSON.stringify({ type: 'history', messages: recent.reverse() }));
    } catch (_) {}

    ws.on('message', async (data) => {
      let msg;
      try {
        msg = JSON.parse(data.toString());
      } catch (_) {
        return;
      }

      if (msg.type !== 'message') return;

      const messageText = msg.text ? String(msg.text).trim().slice(0, 2000) : null;
      const imagePath = msg.image_path ? String(msg.image_path).trim() : null;
      const locationLat = typeof msg.location_lat === 'number' ? msg.location_lat : null;
      const locationLng = typeof msg.location_lng === 'number' ? msg.location_lng : null;
      const locationLabel = msg.location_label ? String(msg.location_label).trim().slice(0, 300) : null;

      if (!messageText && !imagePath && locationLat === null) return;

      const now = new Date().toISOString();
      const senderType = ['ADMIN', 'SUPERVISOR'].includes(user.role)
        ? 'ADMIN'
        : user.role === 'STAFF'
        ? 'STAFF'
        : 'CLIENT';

      try {
        const [msgId] = await db('chat_messages').insert({
          case_id: caseId,
          sender_client_id: senderType === 'CLIENT' ? user.id : null,
          sender_staff_id: senderType !== 'CLIENT' ? user.id : null,
          sender_type: senderType,
          message_text: messageText,
          image_path: imagePath,
          location_lat: locationLat,
          location_lng: locationLng,
          location_label: locationLabel,
          created_at: now
        });

        const saved = {
          id: msgId,
          case_id: caseId,
          sender_client_id: senderType === 'CLIENT' ? user.id : null,
          sender_staff_id: senderType !== 'CLIENT' ? user.id : null,
          sender_type: senderType,
          sender_name: user.full_name,
          message_text: messageText,
          image_path: imagePath,
          location_lat: locationLat,
          location_lng: locationLng,
          location_label: locationLabel,
          created_at: now
        };

        // Citizen-held items should move into the claimant handover flow as
        // soon as a non-poster client starts chatting about them.
        let newStatus = null;
        if (
          senderType === 'CLIENT' &&
          String(caseRow.category || '').toUpperCase() === 'GENERAL_ITEM' &&
          ['UNMATCHED', 'MATCHED', 'NOTIFIED'].includes(
            String(caseRow.status || '').toUpperCase()
          ) &&
          Number(caseRow.posted_by_client_id) !== Number(user.id)
        ) {
          await db('found_cases').where({ id: caseId }).update({
            status: 'CLAIM_SUBMITTED',
            updated_at: new Date().toISOString()
          });
          // Refresh caseRow status for subsequent messages in same connection
          caseRow.status = 'CLAIM_SUBMITTED';
          newStatus = 'CLAIM_SUBMITTED';
        }

        const broadcast = { type: 'message', message: saved };
        // Send to sender too
        if (ws.readyState === 1) {
          ws.send(JSON.stringify(broadcast));
        }
        broadcastToRoom(caseId, broadcast, ws);

        // Broadcast status change so all connected clients update their UI
        if (newStatus) {
          const statusEvent = { type: 'status_change', status: newStatus };
          if (ws.readyState === 1) ws.send(JSON.stringify(statusEvent));
          broadcastToRoom(caseId, statusEvent, ws);
        }
      } catch (_) {}
    });

    ws.on('close', () => {
      removeFromRoom(caseId, ws);
    });

    ws.on('error', () => {
      removeFromRoom(caseId, ws);
    });
  });

  return wss;
}

module.exports = { initWebSocket, broadcastToCase };
