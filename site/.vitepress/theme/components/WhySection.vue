<template>
  <section class="why-section" aria-labelledby="why-title">
    <div class="why-container">
      <p class="why-eyebrow">核心价值</p>
      <h2 id="why-title" class="why-title">
        工具都上了，<em>故障为什么还是靠人扛</em>？
      </h2>
      <p class="why-lead">
        监控、日志、工单各管一段——卡住进度的往往不是缺工具，而是线索、经验与处置把关都落在人身上。
      </p>
      <ol class="why-list">
        <li v-for="p in pains" :key="p.n">
          <span class="why-num" aria-hidden="true">{{ p.n }}</span>
          <h3 class="why-item-title">{{ p.title }}</h3>
          <p class="why-item-desc">{{ p.desc }}</p>
        </li>
      </ol>
    </div>
  </section>
</template>

<script setup lang="ts">
// 五条痛点与 frontend README 定位段同一套话术（统一文案，勿单侧改）
const pains = [
  {
    n: '01',
    title: '告警风暴人肉拼线索',
    desc: '几十条告警同一分钟涌来，关联全靠老师傅凭记忆人肉串联。',
  },
  {
    n: '02',
    title: '经验锁在老师傅脑子里',
    desc: '排查手法口口相传，人一走，同类故障就从头再探一遍。',
  },
  {
    n: '03',
    title: '处置缺硬把关',
    desc: '建议直接进生产，改没改对、敢不敢执行全凭个人手感。',
  },
  {
    n: '04',
    title: '同类故障反复救火',
    desc: '上次花两小时定位的问题，下次换个环境照样重演。',
  },
  {
    n: '05',
    title: '排查过程不可审计',
    desc: '怎么判的、依据什么，事后无从回放，复盘只能靠回忆。',
  },
]
</script>
