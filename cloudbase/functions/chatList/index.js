// 聊天记录列表 GET /api/v1/chat/list（独立部署版）
//
// ⚠️ 与主后端（love-app1）完全独立：不校验 JWT、不读 users 表。
//    客户端自报 userId/partnerId，roomId 配对查询，倒序游标分页；
//    顺带把对方发来的未读消息标记为已读。
const { db, _, getParams } = require('./common');

const DEFAULT_PAGE_SIZE = 20;
const MAX_PAGE_SIZE = 50;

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

  const pageSize = Math.min(
    Math.max(parseInt(params.pageSize, 10) || DEFAULT_PAGE_SIZE, 1),
    MAX_PAGE_SIZE
  );
  // 游标分页：首次为当前时间，之后传上一页最旧一条的 createTime
  const cursor = Number(params.cursor) > 0 ? Number(params.cursor) : Date.now();
  const room = roomIdOf(userId, partnerId);

  try {
    const [listRes, unreadRes] = await Promise.all([
      db
        .collection('chat_messages')
        .where({ roomId: room, createTime: _.lt(cursor) })
        .orderBy('createTime', 'desc')
        .limit(pageSize)
        .get(),
      db
        .collection('chat_messages')
        .where({ roomId: room, authorId: partnerId, isRead: false })
        .count(),
    ]);

    const docs = listRes.data || [];
    const list = docs.map((d) => ({
      id: d._id,
      authorId: d.authorId,
      content: d.content || '',
      isMine: d.authorId === userId,
      isRead: !!d.isRead,
      createTime: d.createTime,
    }));

    const hasMore = docs.length === pageSize;
    const nextCursor = hasMore && docs.length > 0 ? docs[docs.length - 1].createTime : null;

    // 打开聊天即视为已读：把 Ta 发来的未读消息批量标记（尽力而为，不阻塞返回）
    const marked = await db
      .collection('chat_messages')
      .where({ roomId: room, authorId: partnerId, isRead: false })
      .update({ isRead: true, readTime: Date.now() })
      .catch(() => null);

    return {
      code: 0,
      message: 'success',
      data: {
        list,
        hasMore,
        nextCursor,
        unreadCount: unreadRes && unreadRes.total ? unreadRes.total : 0,
        markedRead: !!marked,
      },
    };
  } catch (e) {
    console.error('获取聊天记录失败:', e);
    return { code: 500, message: '服务器内部错误: ' + (e.message || e), data: null };
  }
};
