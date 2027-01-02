// FlClash 覆写脚本：国内域名直连。
// 订阅自带的 148 条域名规则覆盖不全，不在表里的国内站只能靠 GEOIP,CN，
// 遇到海外 CDN / 港澳台 anycast / 新网段就会掉进 MATCH 走代理。
// 在最前面的 MATCH 兜底之前插入 GEOSITE 规则：不抢在订阅自身的广告拦截与
// 显式规则前面，又能让所有国内域名按域名集合命中 DIRECT。
const main = (config) => {
  const extra = ["GEOSITE,private,DIRECT", "GEOSITE,cn,DIRECT"];
  const rules = Array.isArray(config.rules) ? config.rules : [];
  const kept = [];
  for (let i = 0; i < rules.length; i++) {
    if (extra.indexOf(rules[i]) === -1) {
      kept.push(rules[i]);
    }
  }
  let index = kept.length;
  for (let i = 0; i < kept.length; i++) {
    if (String(kept[i]).trim().toUpperCase().indexOf("MATCH,") === 0) {
      index = i;
      break;
    }
  }
  config.rules = kept.slice(0, index).concat(extra, kept.slice(index));
  return config;
};
