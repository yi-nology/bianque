import { defineConfig } from 'vitepress'

export default defineConfig({
  title: '扁鹊 · 智能',
  description:
    '把运维专家的经验，变成 Agent 可执行的诊断。开源多智能体运维诊断平台：意图路由自动分诊，多智能体会诊，审批闸门把关，可自主部署。',
  base: '/bianque/',
  lang: 'zh-CN',
  srcDir: 'docs',
  cleanUrls: true,
  lastUpdated: true,
  // docs/ 六篇正文含指向仓库文件的相对链接（../compose/... 等），站点内不可解析；
  // 按 spec「正文不动」豁免含 ../ 的链接，站内链接仍正常检查。
  ignoreDeadLinks: [/\.\.\//],
  head: [['link', { rel: 'icon', type: 'image/svg+xml', href: '/bianque/logo.svg' }]],
  themeConfig: {
    nav: [
      { text: '首页', link: '/' },
      { text: '文档', link: '/deploy/' },
      { text: 'GitHub', link: 'https://github.com/yi-nology/bianque' },
    ],
    sidebar: {
      '/deploy/': [
        {
          text: '部署',
          items: [
            { text: '快速开始（10 分钟）', link: '/deploy/QUICKSTART' },
            { text: 'Compose 运维手册', link: '/deploy/COMPOSE' },
            { text: 'Kubernetes 部署', link: '/deploy/KUBERNETES' },
            { text: '配置与密钥', link: '/deploy/CONFIGURATION' },
            { text: '离线 / 内网部署', link: '/deploy/OFFLINE' },
            { text: '升级与回滚', link: '/deploy/UPGRADE_ROLLBACK' },
          ],
        },
      ],
    },
    search: { provider: 'local' },
    outline: { label: '本页目录', level: [2, 3] },
    docFooter: { prev: '上一篇', next: '下一篇' },
    darkModeSwitchLabel: '主题',
    sidebarMenuLabel: '菜单',
    returnToTopLabel: '回到顶部',
    lastUpdatedText: '最后更新',
    footer: {
      message: 'Apache-2.0 License · 望闻问切，治理前置',
      copyright: '© 2026 yi-nology',
    },
  },
})
