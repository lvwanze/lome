// 发送聊天消息 POST /api/v1/chat/send（独立部署版）
//
// ⚠️ 与主后端（love-app1）完全独立：不校验 JWT、不读 users 表。
//    身份由客户端自报（userId/partnerId），roomId 由双方 ID 排序拼出，
//    仅用于联调测试；迁移回主后端时恢复 getAuthUser 即可，数据结构不变。
// 存储集合：chat_messages
const { db, getParams } = require('./common');

const MAX_CONTENT = 500; // 聊天消息上限

// 由双方 userId 生成稳定的会话房间号（顺序无关）
function roomIdOf(a, b) {
  return [a, b].sort().join('__');
}

exports.main = async (event) => {
  const params = getParams(event);

  const userId = typeof params.userId === 'string' ? params.userId : '';
  const partnerId = typeof params.partnerId === 'string' ? params.partnerId : '';
  if (!userId || !partnerId) {
    return { code: 4001, message: '缺少 userId 或 partnerId [debug event keys: ' + Object.keys(event).join(',') + ']', data: null };
  }
  if (userId === partnerId) {
    return { code: 4004, message: '不能和自己聊天', data: null };
  }

  const content = typeof params.content === 'string' ? params.content.trim() : '';
  if (!content) {
    return { code: 4004, message: '消息内容不能为空', data: null };
  }
  if (content.length > MAX_CONTENT) {
    return { code: 4004, message: `消息最多${MAX_CONTENT}字`, data: null };
  }

  const now = Date.now();
  try {
    const res = await db.collection('chat_messages').add({
      roomId: roomIdOf(userId, partnerId),
      authorId: userId,
      partnerId: partnerId,
      content: content,
      isRead: false,
      createTime: now,
    });

    return {
      code: 0,
      message: 'success',
      data: {
        id: res.id || (res.data && res.data.id) || '',
        content: content,
        createTime: now,
      },
    };
  } catch (e) {
    console.error('发送聊天消息失败:', e);
    return { code: 500, message: '服务器内部错误: ' + (e.message || e), data: null };
  }
};
