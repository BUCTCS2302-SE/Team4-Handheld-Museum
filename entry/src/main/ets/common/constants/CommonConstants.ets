import { BASE_URL } from './ApiConstants'

export class CommonConstants {
  static readonly TAB_HOME = 0
  static readonly TAB_EXPLORE = 1
  static readonly TAB_SEARCH = 2
  static readonly TAB_PROFILE = 3

  static readonly PAGE_SIZE = 20

  static readonly ERA_LIST: string[] = ['西周', '周朝', '东周', '秦朝', '汉朝', '西汉', '东汉', '六朝', '南北朝', '南朝', '北朝', '北魏', '北齐', '隋朝', '唐朝', '五代', '辽朝', '宋朝', '北宋', '金朝', '南宋', '元朝', '明朝', '清朝', '中华民国']
  static readonly TYPE_LIST: string[] = ['容器', '纺织品', '雕塑', '绘画', '服装（包括配饰）', '印刷品', '家具/家具', '工具/设备', '仪式性的', '架构（包括碎片）', '牌匾/浮雕/瓷砖', '珠宝', '照明', '书籍/手稿/信息人工制品', '武器和盔甲馆部', '餐具/烹饪设备', '玩具（包括玩偶、游戏、木偶）', '乐器', '钟表', '硬币与奖章', '图纸']
  static readonly MUSEUM_LIST: string[] = ['The Metropolitan Museum of Art', 'Philadelphia Museum of Art']
  static readonly MATERIAL_LIST: string[] = ['青铜', '搪瓷镀金硬瓷', '玉（软玉）', '硬质瓷', '翡翠', '瓷器', '丝绸', '银', '陶器', '象牙', '水晶', '金属丝']

  static readonly SORT_OPTIONS: string[] = ['默认', '热度', '年代', '最新']
  static readonly SORT_VALUES: string[] = ['default', 'hot', 'era', 'newest']

  static resolveImageUrl(url: string): string {
    if (!url) return ''
    if (url.startsWith('http')) return url
    return `${BASE_URL}${url}`
  }
}
