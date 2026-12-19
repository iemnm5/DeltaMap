# Delta Map Changelog

## v0.2.9

- Hide the map and lap list to keep just the delta bar. Timing and lap recording continue. Switch to Local for a rotating, heading-up view or Full to see the entire track. Lap review uses the full map.
- 新增折叠模式，仅保留 Delta 条，继续计时和记录圈速。局部地图跟随车头旋转，车头朝上。可随时切回全图，回看历史圈时自动显示全图。

## v0.2.8-beta

- Timing now targets one segment per 40 m of timed distance, with 120 to 1,000 segments and five speed intervals per segment. Existing references are interpolated in memory until a new personal best replaces them. Colour thresholds are unchanged.
- 按计时路段长度动态分段，目标每段约 40 米，最少 120 段，最多 1000 段。旧参考圈通过插值继续使用，刷新有效最快圈后才写入新数据。颜色浓度不变。

## v0.2.7-beta

- Added timer-based starts and result-based finishes for split timing layouts such as Nordschleife Tourist and point-to-point stages. The first confirmed run establishes the timed distance. Open routes no longer draw a line back to the start when their endpoints are far apart.
- 针对纽北游客圈、点对点山路等起终点分离布局，增加计时器起跑和完赛成绩识别，按实际计时范围划分热力图。距离较远的开放路线首尾不再连线。

## v0.2.6

- Updated driver colours and rank contrast. Connected cars in pit boxes and the pit lane now use the same numbered markers as cars on track.
- Fixed a stale CUT flag that could prevent a valid faster lap from updating the reference after an invalid out lap or flying lap.
- 更新车辆标记配色与排名数字对比度，维修位和维修通道内的在线车辆也使用赛道上的排名圆标。
- 修复出场圈或飞行圈 CUT 后，下一圈有效最快成绩可能无法更新参考圈的问题。

## v0.2.5

- Online driver positions are now included in the main release. Hover over the HUD to choose Off, Auto or On and switch between colour and monochrome position markers. Auto shows nearby traffic in practice, the field from pit exit in qualifying, and the field from the grid in races.
- 线上多人地图并入正式版。悬停 HUD 可将车手显示切换为关闭、自动或常开，并选择彩色或单色排名标记。自动模式在练习时按距离显示车流，排位从出站开始，正赛从发车格开始。

## v0.2.2

- Progressive overlay keeps the previous lap on the map. Each completed segment replaces its previous colour and gains a white outline. Segments awaiting an update retain their black outline. Hover over the HUD to switch back to the default five-second hold.
- 新增「逐段覆盖」热力图模式：冲线后保留上一圈的颜色，每跑完一段便覆盖为本圈数据。白边表示本圈已更新，黑边表示尚未更新。悬停 HUD 可切回默认的「延时刷新」。

## v0.2.1

- Entering the pits no longer triggers a CUT badge on its own. Once the live HUD shows CUT, that lap keeps its badge in lap history.
- 修正 CUT 误标。经过维修区不再单独触发 CUT，当前圈一旦显示 CUT，冲线后历史记录也会保留 CUT 标记。

- If you leave the pits with a previous lap selected, Delta Map automatically returns to the live map when you cross the timing line to start your first flying lap. You can review the selected lap throughout the out lap.
- 在维修区选中历史圈后，可以一直回看到出场圈结束。冲过计时线开始第一个飞行圈时，地图会自动切回实时显示。

- If the window scale looks wrong, unlock the HUD and click the percentage between the minus and plus buttons to restore the default size (100%, 540 pixels wide).
- 新增窗口大小复位功能。窗口缩放比例异常时，解锁插件并点击「＋」「－」之间的百分比按钮，即可恢复默认大小（100%，宽 540 像素）。
