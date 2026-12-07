// 发送聊天消息 POST /api/v1/chat/send
// 存储集合：chat_messages（纯文本，双方各一条记录可查）
const { db, getParams, getAuthUser } = require('./common');

const MAX_CONTENT = 500; // 聊天消息上限，比留言宽松

exports.main = async (event) => {
  const params = getParams(event);

  const { userId, partnerId, error } = await getAuthUser(event);
  if (error) return error;
  if (!partnerId) {
    return { code: 4006, message: '尚未绑定伴侣，无法发送消息', data: null };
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
    return { code: 500, message: '服务器内部错误', data: null };
  }
};
