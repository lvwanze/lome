<!-- 标题格式：feat: xxx / fix: xxx / docs: xxx -->

## 改了什么

<!-- 一句话 + 要点列表，指向具体页面/文件 -->

## 怎么验证

- 操作路径：
- 截图 / 录屏：

## 影响面

- [ ] 只改了我负责的文件（对照 OWNERS.md）
- [ ] 涉及共享文件（列出文件，并已 @队长 review）
- [ ] 涉及接口变更（已先更新 docs/api-contract.md）

## 自检

- [ ] `dart format` 已执行（只格式化本 PR 改过的文件）
- [ ] `flutter analyze` 无新增 error
- [ ] 用户视角走查：主流程 / 空态 / 加载 / 失败 / 连点 3 次
- [ ] 未提交 .env、密钥、node_modules
