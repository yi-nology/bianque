import { defineConfig } from 'vitepress'

export default defineConfig({
  title: '扁鹊 Bianque',
  description: '面向 Linux 服务器的通用智能运维诊断平台',
  base: '/bianque/',
  lang: 'zh-CN',
  srcDir: 'docs',
  cleanUrls: true,
  // docs/ 六篇正文含指向仓库文件的相对链接（../compose/... 等），站点内不可解析；
  // 按 spec「正文不动」豁免含 ../ 的链接，站内链接仍正常检查。
  ignoreDeadLinks: [/\.\.\//],
  head: [['link', { rel: 'icon', type: 'image/svg+xml', href: '/bianque/logo.svg' }]],
})
