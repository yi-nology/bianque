import { h } from 'vue'
import type { Theme } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import HeroBadge from './components/HeroBadge.vue'
import HeroChips from './components/HeroChips.vue'
import WhySection from './components/WhySection.vue'
import './custom.css'

// loopforge.cn 同构的首页三件套，走默认主题槽位插进 hero/六卡之间：
// 品类徽章（hero 上方）→ 能力短签（CTA 后、文本列内）→ #why 痛点区（六卡之前）
export default {
  extends: DefaultTheme,
  Layout: () =>
    h(DefaultTheme.Layout, null, {
      'home-hero-before': () => h(HeroBadge),
      'home-hero-actions-after': () => h(HeroChips),
      'home-features-before': () => h(WhySection),
    }),
} satisfies Theme
