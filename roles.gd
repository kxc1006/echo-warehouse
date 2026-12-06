extends RefCounted

enum { ECHO, SCENT, QUIET, HEAVY, DASH, STEALTH }

const NAMES := ["回声", "嗅迹", "静频", "重臂", "飞步", "潜行"]
const SPECIALTIES := ["听觉侦察", "路线追踪", "抗震突入", "负重支援", "机动接应", "静步绕行"]
const DETAILS := [
	"远处视野衰减。近距离脚步会在墙后留下短暂的青色回声。",
	"按住 Q 查找气味。追踪过久会头痛，停下按住 X 调息。",
	"听不到环境声。无视震撼造成的迟滞和耳鸣，仍会被白光影响。",
	"平时移动慢，搬信标箱不会额外减速。靠近倒地队友按 F 拖行。",
	"跑得快，手枪弹仓较小。按 Q 侧闪，携带信标箱时失去速度优势。",
	"脚步更难被守卫听见。声控门需队友代开，单人可绕北侧检修通道。",
]
const COLORS := [Color("78dbe3"), Color("ffc17d"), Color("a7c0ff"), Color("e7ad87"), Color("b5de90"), Color("cab1ef")]


static func magazine(role: int) -> int:
	return 6 if role == DASH else 8
