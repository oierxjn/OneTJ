2.6.2 (21)
---
Version: 2.6.2
Build Time: 2026.11.30-19:04

### Update Log:
+ 登录改为可选：未登录也能进入应用，仪表板显示欢迎与登录入口，课表 / 成绩 / 四六级 / 考试页展示「需要登录」空态，登录页可「以游客身份继续」
+ 新增登录失效横幅：首页顶部提示「登录已失效，当前展示缓存数据」，何时重新登录由用户决定
* 登录失效不再强制跳回登录页，仪表板与课表继续展示缓存：忽略缓存有效期，但仍校验学期，学期与缓存校历不一致时不展示
* 登出改为全有或全无：本地缓存清理失败即拒绝登出并提示重试；Cookie 清理失败只作降级提醒，不阻塞登出
* 修复离线冷启动被误判为登录失效：仅确定性凭证失败才判为失效，网络瞬时错误按已登录处理
* 修复令牌竞态误登出：并发刷新改为单飞，令牌写入改为一次性加载 + CAS，旧请求的 401 不再覆盖新登录
* 修复服务端以 HTTP 200 包装的 OAuth 错误未被识别，invalid_grant 等按凭证失效处理；POST 请求的 401 也上报会话状态
* 修复仪表板部分数据加载失败时连弹多条英文报错，合并为一条本地化提示
* 更换全新应用图标，母版改为满幅设计并重出全平台（Android / iOS / macOS / Windows / Web / OHOS）

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.6.1 (20)
---
Version: 2.6.1
Build Time: 2026.09.28-17:26

### Update Log:
+ 新增登录态统一管理：会话失效（令牌缺失、刷新令牌过期、服务端拒绝刷新）时自动跳回登录页
+ 新增启动引导失败处理：初始化出错时提供「重新加载 / 退出」面板，不再停留在启动页
* 修复周一当天课表显示上一周周数的问题（跨周刷新边界固定为周一）

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.6.0 (19)
---
Version: 2.6.0
Build Time: 2026.09.22-14:14

### Update Log:
+ 新增波尔扭摆实验，支持周期表格与振幅表格录入，用对数逐差法和作图法计算阻尼系数 β
+ 新增物理实验草稿自动保存与恢复，覆盖所有实验
+ 新增课程表「刷新课表」动作，可绕过缓存强制拉取最新课表
+ 一级页面改用纤细顶行并移除 AppBar，课程表操作收进动作拨盘（回到今天 / 刷新课表）
* 设置页改为即改即存，移除顶部保存按钮与保存提示
* 更换应用图标，Android 新增自适应图标（前景层 + 品牌色背景）
* 修复 Android/iOS 上日志导出静默回退到应用私有目录的问题，改用标准 file_picker
* 修复日志导出防重名文件名日期重复、难以阅读的问题
* 修复课程表加载完成后滚轮未同步到当前周次的问题

### Contributors:
[oierxjn](https://github.com/oierxjn)
[WALKERKILLER](https://github.com/WALKERKILLER)

2.5.0 (18)
---
Version: 2.5.0
Build Time: 2026.08.17-11:34

### Update Log:
+ 新增大学英语四、六级成绩查询功能，支持查询笔试与口试成绩
+ 新增我的考试查询功能，查看本学期考试时间、考场与课程考试安排
+ 新增主页布局选择，支持“底部导航”与“功能网格主页”两种模式，预设多套 3D 功能图标
+ 新增功能网格首页与返回主页按钮
* 优化窄屏四列功能网格布局适配
* 修复登录授权回调错误处理，校验 error/code 参数并暂时禁用未开通的 scope
* 重构各页面路由与导航栈管理，统一依赖注入与登录态 token 生命周期管理
* 升级 HarmonyOS Flutter SDK，新增桌面平台 quickjs_engine 插件支持

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.4.5 (17)
---
Version: 2.4.5
Build Time: 2026.06.28-00:00

### Update Log:
+ 新增弗兰克-赫兹实验功能，支持 160 组实验数据录入与自动分析（峰值法/谷值法/综合第一激发电位）
+ 新增主题颜色自定义功能，支持亮/暗双模式独立配色、跟随系统、5 套内置预设
+ 新增配色方案分享复制与从分享文本导入功能
+ 新增日志文件导出功能，支持保存到文件/导出到目录/打开已导出文件
+ 重构 Code2Token JSON 解析，支持字段级详细报错，异常信息自动脱敏 token 敏感字段
+ 重构启动页主题初始化流程，MaterialApp 接入 ListenableBuilder 响应主题变更
* 调整物理实验列表视图内边距和间距

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.4.4 (16)
---
Version: 2.4.4
Build Time: 2026.04.06-00:55

### Update Log:
+ 新增光栅衍射实验的相对误差计算与结果展示
* 修复衍射光栅实验的校准逻辑问题
* 简化衍射光栅实验界面并优化输入交互
* 重构衍射光栅视图模型的派生状态管理，提升界面响应性能
+ 补充衍射光栅实验预设与相关测试用例

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.4.3 (15)
---
Version: 2.4.3
Build Time: 2026.04.03-00:37

### Update Log:
+ 新增日志文件查看器，支持在应用内浏览日志文件
+ 新增光栅衍射测定光波波长实验功能
* 重构应用更新流程为协调器模式，补充迁移链接复制与失败处理
* 修复日志查看器异步加载冲突与课表索引缺失字段的日志记录问题
+ 新增无代理环境测试脚本，并补充日志、应用更新与光栅实验测试用例

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.4.2 (14)
---
Version: 2.4.2
Build Time: 2026.04.01-14:30

### Update Log:
+ 新增应用更新迁移能力，支持版本迁移流程与事件处理
* 优化外部启动服务的 URL 解析逻辑，改进应用更新迁移流程
* 移除鸿蒙平台手动下载更新的多余文案，并补充应用更新模型测试

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.4.1 (13)
---
Version: 2.4.1
Build Time: 2026.03.29-14:32

### Update Log:
+ 新增迈克尔逊干涉仪实验计算功能
+ 新增公式渲染与预设值填充，优化实验结果展示与数值格式化
* 引入 `get_it` 依赖注入并统一视图模型基类，重构应用更新相关架构
* 完善应用更新下载/安装流程，补充下载进度、阶段显示、跳过版本与失败清理
* 修复壁纸编辑器内置壁纸项处理和应用更新中的下载进度、文件清理等问题

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.3.0 (12)
---
Version: 2.3.0
Build Time: 2026.03.21-02:58

### Update Log:
+ 新增应用自动更新功能，支持 Windows/Android 版本检测、下载与安装流程
+ 新增启动页自定义壁纸与壁纸编辑器，支持内置壁纸、本地文件选择与预览
+ 优化仪表盘加载动画与课表周数显示表现
* 修复设置变更后首页即将到来的课程未重新规划的问题
* 修复即将到来的课程在时间到达后未及时切换状态的问题
* 优化壁纸路径解析、缓存与预览错误处理，提升启动页稳定性

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.2.4 (11)
---
Version: 2.2.4
Build Time: 2026.03.13-16:00

### Update Log:
* 重构缓存仓库体系，统一课程表、学生信息、成绩与校历缓存实现
+ 新增课程表/学生信息/本科生成绩仓库测试用例，提升数据层稳定性
+ 新增课程表“上次同步时间”显示，并优化学期键解析与缓存读取性能
+ 新增即将到来的课程“进行中”状态标识，修复课程状态判断逻辑
* 修复设置页闪烁、跨周校历拉取延迟与课程表缓存元数据读取问题
* 修复 OHOS 设备信息获取并优化相关依赖版本

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.2.3 (10)
---
Version: 2.2.3
Build Time: 2026.03.07-00:24

### Update Log:
+ 新增应用内文件日志记录能力，并重构日志模块命名与结构
+ 新增旧版本 Hive 数据清理功能，补充设置页清理入口并修复状态刷新问题
+ 新增用户信息收集策略、学生信息缓存与开发者调试上传能力
+ 新增课程详情底部弹窗与设置页卡片状态可视化，优化界面分区布局
* 修复切换用户后不上传数据、上传请求头缺失与上传中状态残留问题
* 优化 Windows 卸载清理用户数据与日志的安装配置

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.2.2 (9)
---
Version: 2.2.2
Build Time: 2026.03.04-10:21

### Update Log:
+ 新增关于页，补充应用信息、贡献者、鸣谢、QQ群二维码与复制功能
+ 新增 Hive 数据迁移功能，改善版本升级后的本地数据兼容性
* 优化仪表盘卡片布局与样式表现
* 调整 WebView 存储路径，修复潜在权限问题
* 新增跨平台应用版本更新脚本，并补充 Windows 路径相关构建配置

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.2.1 (8)
---
Version: 2.2.1
Build Time: 2026.03.03-00:51

### Update Log:
+ 新增首页“即将到来的课程”显示策略配置（本周 / 今日 / 按数量）
+ 优化并修复设置页课程数量编辑体验，支持数量变化实时回显
+ 修复切换显示模式后因隐藏输入项导致的保存失败问题
+ 修复 DashboardUpcomingMode 非法值回退逻辑，默认值行为与全局配置保持一致
+ 优化仪表盘课程卡片与时间徽章布局，并改进即将到来课程计算逻辑
+ 优化课表时间轴展示，增加时间标签起止时间并补充动画/组件拆分

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.2.0 (7)
---
Version: 2.2.0
Build Time: 2026.03.02-09:36

### Update Log:
+ 新增课程时间段配置与校验逻辑
+ 设置页支持时间槽编辑、异常处理与开发者模式
+ 新增应用日志系统，并提供日志查看能力
+ 修复默认时间槽结束分钟数问题并优化构建配置

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.1.0 (6)
---
Version: 2.1.0
Build Time: 2026.02.11-12:37

### Update Log:
+ 新增成绩查询功能（含本科生成绩模型、接口与缓存）
+ 新增工具页入口并接入成绩相关视图
+ 重构设置页状态管理，补充最大周数与重置设置能力
+ 优化课表滚动同步及错误处理，提升交互稳定性

### Contributors:
[oierxjn](https://github.com/oierxjn)

2.0.0 (5)
---
Version: 2.0.0
Build Time: 2026.02.05-00:58

### Update Log:
+ 完成跨平台重构，统一 Android/Windows/OpenHarmony 基础能力
+ 实现登录与鉴权流程（OAuth、Token 存储与刷新）
+ 新增首页与课程表模块，支持教学周展示和“跳转到今天”
+ 完成设置、路由与本地化重构，优化多语言与导航结构
+ 增强异常处理、缓存持久化与网络解析稳定性
+ 新增 Windows 安装包配置及应用图标资源

### Contributors:
[oierxjn](https://github.com/oierxjn)

1.1.0 (4)
---
Version: 1.1.0
Build Time: 2026.01.28-13:05

### Update Log:
+ 新增绩点查询功能
- 删除通知详情中的其他应用打开按钮

### Contributors:
[oierxjn](https://github.com/oierxjn)

1.0.1 (3)
---
Version: 1.0.1
Build Time: 2025.12.28-21:05

### Update Log:
* 优化UI设计
* 大规模重构兼容

### Contributors:
[oierxjn](https://github.com/oierxjn)  
[streetartist](https://github.com/streetartist)

1.0.0 (2)
---
Version: 1.0.0  
Build Time: 2025.12.26-0:32

### Update Log:
+ 隐私政策页面

### Contributors:
[oierxjn](https://github.com/oierxjn)

0.0.1 (1)
---
Version: 0.0.1  
Build Time: 2025.12.25-20:41

### Update Log:
+ 单日课表
+ 物理实验计算

### Contributors:
[oierxjn](https://github.com/oierxjn)
