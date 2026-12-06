# 研发与 QA

## 版本记录

- 0.1–0.2 搭建双层仓库、双人联机、六名干员和装卸区，加入角色各自的感知与移动限制。
- 0.3 加入五把枪、共享武器架、双枪槽和轮换的信标货台。
- 0.4 加入四格背包、物资重量和估值、掉包与交接、重载限用手枪、共同撤离和本机仓库。
- 0.5 加入独立靶场，分别调整五把枪的开镜、后坐力、回正和命中反馈。
- 0.6 更新枪械、仓库材质与灯光，加纸靶，并重新对齐第一人称握持、枪口和瞄具。
- 0.7 更新第一人称手臂，加入换匣、散射枪逐颗装填和切枪动作。

## 0.7 验证

- [x] Windows 发行版录制了手枪退匣、卡宾枪插匣、散射枪装填和切枪画面。
- [x] 双手各有 16 根骨骼，换弹时辅助手跟随动画，装填结束只结算一次弹药。
- [x] 切枪期间禁射，旧枪放低再替换模型，取消未完成的装填不会扣储备弹。
- [x] 散射枪在缺三发的测试中展示三次装填，并从储备扣除三发。
- [x] 同机双开同步切枪与换弹，房主结算客户端弹药，随后共同撤离。
- [x] 靶场枪感、角色能力、守卫、单人行动与搜刮撤离通过回归。
- [ ] 针对五把枪继续人工检查极端视角的手指穿插。

## 0.6 验证

- [x] Windows 发行版在 RTX 5080 上使用 Forward+，检查主菜单、靶场和仓库的实机画面。
- [x] 五把枪能切换并开镜，各自的后坐力、命中、击倒和打墙反馈通过靶场测试。
- [x] 单人路线、角色能力、武器架、背包交接、掉包和撤离入库通过回归。
- [x] 同机双开验证远端开镜与射击、共享物资、共同撤离和各自入库。
- [x] 干净目录重新导入工程并跑通靶场测试。
- [ ] 两台实体电脑测试联机延迟与重连。
- [ ] 测试其他显卡的帧率和画面可读性。
- [ ] 用正式骨骼手臂校对五把枪的握持、切枪与装填动作。

## 第三方素材

下列模型和贴图由各素材页标为 CC0。它们的许可适用于所列素材。

- Poly Haven 的两把手枪变体基于 Mateusz Sadek 的扫描模型。[Service Pistol](https://polyhaven.com/a/service_pistol)
- Poly Haven 的仓库箱组、地坪、混凝土、钢板和环境图。[Old Military Crate](https://polyhaven.com/a/old_military_crate) · [Hangar Concrete Floor](https://polyhaven.com/a/hangar_concrete_floor) · [Concrete Wall 008](https://polyhaven.com/a/concrete_wall_008) · [Metal Plate](https://polyhaven.com/a/metal_plate) · [Small Workshop](https://polyhaven.com/a/small_workshop)
- 卡宾枪使用 nisu 的模型和贴图。[OpenGameArt · M4A1](https://opengameart.org/content/m4a1-assault-rifle)
- 冲锋枪、散射枪、红点瞄具和消音器使用 3D Assets 的模型。[FPS Guns and Shooting Range](https://3dassets.dev/packs/fps-weapon-set-and-firing-range)
- 左右手基于 Innerscene 从 MakeHuman/MPFB 制作的手部模型。项目重新设置了握姿，给双手配置了皮革和护指材质。[Posable Anatomical Right Hand](https://www.innerscene.com/tools/library/3d-parts/posable-anatomical-right-hand-f6098b4f)
- 手套和衣袖使用 Poly Haven 的皮革和粗布法线、粗糙度贴图。[Fabric Leather 01](https://polyhaven.com/a/fabric_leather_01) · [Rough Linen](https://polyhaven.com/a/rough_linen)
