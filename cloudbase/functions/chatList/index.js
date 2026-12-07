// 聊天记录列表 GET /api/v1/chat/list?pageSize=20&cursor=xxx
// 返回双方消息（按 createTime 倒序、游标分页），前端反转后正序展示。
// 顺带把伴侣发来的未读消息标记为已读。
const { db, _, getParams, getAuthUser } = require('./common');

const DEFAULT_PAGE_SIZE = 20;
const MAX_PAGE_SIZE = 50;

exports.main = async (event) => {
  const params = getParams(event);

  const { userId, partnerId, error } = await getAuthUser(event);
  if (error) return error;
  if (!partnerId) {
    return { code: 4006, message: '尚未绑定伴侣', data: null };
  }

  const pageSize = Math.min(
    Math.max(parseInt(params.pageSize, 10) || DEFAULT_PAGE_SIZE, 1),
    MAX_PAGE_SIZE
  );
  // 游标分页：首次为当前时间，之后传上一页最旧一条的 createTime
  const cursor = Number(params.cursor) > 0 ? Number(params.cursor) : Date.now();

  // 情侣对话 = 我发的 + Ta发的，两条 where 并行查后合并（避免依赖 _.or）
  const mineWhere = { authorId: userId, partnerId: partnerId, createTime: _.lt(cursor) };
  const partnerWhere = { authorId: partnerId, partnerId: userId, createTime: _.lt(cursor) };

  try {
    const [mineRes, partnerRes, unreadRes] = await Promise.all([
      db.collection('chat_messages').where(mineWhere).orderBy('createTime', 'desc').limit(pageSize).get(),
      db.collection('chat_messages').where(partnerWhere).orderBy('createTime', 'desc').limit(pageSize).get(),
      db
        .collection('chat_messages')
        .where({ authorId: partnerId, partnerId: userId, isRead: false })
        .count(),
    ]);

    const docs = [...(mineRes.data || []), ...(partnerRes.data || [])]
      .sort((a, b) => b.createTime - a.createTime)
      .slice(0, pageSize);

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
    const unreadRes2 = await db
      .collection('chat_messages')
      .where({ authorId: partnerId, partnerId: userId, isRead: false })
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
        markedRead: !!unreadRes2,
      },
    };
  } catch (e) {
    console.error('获取聊天记录失败:', e);
    return { code: 500, message: '服务器内部错误', data: null };
  }
};
