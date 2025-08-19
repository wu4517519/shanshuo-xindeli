%%----------------------------------------------------
% 活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(ets_holiday, holiday).                                %% 活动表ets
-define(holiday_expire_tab, holiday_expire).                  %% 活动过期数据
-define(holiday_expire_tab_path, "dets/holiday_expire.dets"). %% 活动过期数据存储位置

-define(holiday_role_cache, holiday_role_cache).            %% 角色总活动缓存
-define(holiday_role_son_cache, holiday_role_son_cache).    %% 角色子活动缓存

%% 检查过期活动时间
-define(holiday_check_erpire_time, {6, 0, 0}).

%% 状态
-define(holiday_status_not, 0).    %% 未激活
-define(holiday_status_act, 1).    %% 已激活
-define(holiday_status_after, 2).  %% 已领取
-define(holiday_status_erpire, 3). %% 已过期

-define(holiday_type_normal, 0).    %% 运营活动
-define(holiday_type_opensrv, 1).   %% 开服活动
-define(holiday_type_mergesrv, 2).  %% 合服活动
-define(holiday_type_role, 3).      %% 个人活动
-define(holiday_type_wonderful, 4). %% 精彩活动

%% Aim（目标）参数枚举值
-define(holiday_ext_reward_len, 1).       %% 奖励列表切点
-define(holiday_ext_limit_num, 2).        %% 次数限制
-define(holiday_ext_type, 3).             %% Aim类型
-define(holiday_ext_target, 4).           %% 目标
-define(holiday_ext_target_val, 5).       %% 目标值
-define(holiday_ext_count, 6).            %% 计数
-define(holiday_ext_limit_type, 7).       %% 限制类型 1 周限购 2 累计限购 3 新手商城活动期内限购
-define(holiday_ext_boss_id, 8).          %% BOSSID
-define(holiday_ext_boss_icon, 9).        %% BOSS展示图标
-define(holiday_ext_boss_min_power, 10).  %% BOSS击杀最小战力
-define(holiday_ext_boss_replayid, 11).   %% BOSS击杀录像ID
-define(holiday_ext_boss_recommend_power, 12).  %% BOSS击杀推荐战力
-define(holiday_ext_charge_back_max_num, 13).   %% 充值返利最大次数
-define(holiday_ext_charge_back_has_num, 14).   %% 充值返利已用次数
-define(holiday_ext_charge_back_can_num, 15).   %% 充值返利可用次数
-define(holiday_ext_charge_back_out_item, 16).  %% 充值返利已出道具id
-define(holiday_ext_charge_back_rmb, 17).       %% 充值返利充值人民币
-define(holiday_ext_partner_bid, 18).           %% 神将活动神将id
-define(holiday_ext_partner_item_bid, 19).      %% 神将活动消耗道具id
-define(holiday_ext_partner_item_num, 20).      %% 神将活动消耗道具数量
-define(holiday_ext_partner_item2_bid, 21).      %% 神将活动弹窗道具id
-define(holiday_ext_partner_item2_num, 22).      %% 神将活动弹窗道具数量
-define(holiday_ext_charge_do_count, 23).       %% 单充累计可领取次数
-define(holiday_ext_charge_charge_str, 24).      %% 节日登陆客户端提示语
-define(holiday_ext_charge_sale_dis, 25).        %% 打折信息
-define(holiday_ext_old_price, 26).              %% 原价
-define(holiday_ext_price, 27).                  %% 折后价
-define(holiday_ext_cli_goto, 28).               %% 客户端跳转类型(称号礼活动需要,?holiday_ext_cli_goto_)
-define(holiday_ext_expend_id, 29).              %% 消耗物品id
-define(holiday_ext_expend_num, 29).             %% 消耗物品数量
-define(holiday_ext_lable, 30).             %% 是否加超值标签
-define(holiday_ext_rebate_gold, 31).       %% 返利钻石
-define(holiday_ext_acc_count, 32).         %% 累计数量
-define(holiday_ext_charge_id, 33).         %% 充值id
-define(holiday_ext_title, 34).           %% 礼包标题
-define(holiday_ext_skin, 35).           %% 皮肤id
-define(holiday_ext_show_item, 36).      %% 展示的物品ID
-define(holiday_ext_show_num, 37).      %% 展示的物品数量
-define(holiday_ext_rest_rmb, 38).      %% 剩余需要充值的RMB
-define(holiday_ext_sort, 39).          %% 排序
-define(holiday_ext_effects_id, 40).          %% 特效id
-define(holiday_ext_icon_res_id, 41).          %% 商业区礼包图标资源id
-define(holiday_ext_cond_lev, 200).       %% 等级限制

%% 客户端跳转
-define(holiday_ext_cli_goto_chage, 1).               %% 充值
-define(holiday_ext_cli_goto_month_card, 2).          %% 月卡
-define(holiday_ext_cli_goto_charge_invest, 3).       %% 投资计划
-define(holiday_ext_cli_goto_charge_fund, 4).         %% 成长基金


%% 协议整型拓展参数
-define(holiday_int_args_aim_title, 1). %% 子活动背景资源ID
-define(holiday_int_args_aim_award_id, 2). %% 称号礼活动总奖励称号ID
-define(holiday_int_args_status, 3). %% 当前活动状态
-define(holiday_int_args_camp_id, 4).     %% 当前活动ID

%% 1:充值类;2:消费类;3:功能类;4:在线类 5:趣味类 6:其它类 7:排行榜

%% 1001 - 1999 91001-91999 充值类

-define(hd_1003_charge_invest, 1003).                          %% 投资计划活动
-define(hd_91003_charge_invest, 91003).                        %% 开服 投资计划活动
-define(hd_991003_charge_invest, 991003).                      %% 个人注册 投资计划活动

-define(hd_1004_super_gift, 1004).                      %% 超值礼包
-define(hd_91004_super_gift, 91004).                    %% 开服 超值礼包
-define(hd_991004_super_gift, 991004).                  %% 个人注册 超值礼包

-define(hd_1005_charge_acc, 1005).                      %% 累充
-define(hd_91005_charge_acc, 91005).                    %% 开服 累充
-define(hd_991005_charge_acc, 991005).                  %% 个人注册 累充

-define(hd_1006_charge_sale, 1006).                     %% 限时礼包
-define(hd_91006_charge_sale, 91006).                   %% 开服 限时礼包
-define(hd_991006_charge_sale, 991006).                 %% 个人注册 限时礼包

-define(hd_1007_charge_loss_gold, 1007).                %% 累计消费（可以根据物品ID，不过最好用简化版的1023）
-define(hd_91007_charge_loss_gold, 91007).              %% 开服 累计消费
-define(hd_991007_charge_loss_gold, 991007).            %% 个人注册 累计消费

-define(hd_1008_charge_fund, 1008).                          %% 成长基金活动
-define(hd_91008_charge_fund, 91008).                        %% 开服 成长基金活动
-define(hd_991008_charge_fund, 991008).                      %% 个人注册 成长基金活动

-define(hd_1009_charge_back, 1009).                          %% 充值返利活动
-define(hd_91009_charge_back, 91009).                        %% 开服 充值返利活动
-define(hd_991009_charge_back, 991009).                      %% 个人注册 充值返利活动

-define(hd_1011_charge_login, 1011).                          %% 节日登录活动
-define(hd_91011_charge_login, 91011).                        %% 开服 节日登录活动
-define(hd_991011_charge_login, 991011).                      %% 个人注册 节日登录活动

-define(hd_1012_charge_charge, 1012).                          %% 单笔充值
-define(hd_91012_charge_charge, 91012).                        %% 开服 单笔充值
-define(hd_991012_charge_charge, 991012).                      %% 个人注册 单笔充值

-define(hd_1013_charge_acc, 1013).                      %% 限时累充
-define(hd_91013_charge_acc, 91013).                    %% 开服 限时累充
-define(hd_991013_charge_acc, 991013).                  %% 个人注册 限时累充

-define(hd_1014_charge_sale_star, 1014).                %% 英雄升星直购礼包
-define(hd_91014_charge_sale_star, 91014).              %% 开服 英雄升星直购礼包
-define(hd_991014_charge_sale_star, 991014).            %% 个人注册 英雄升星直购礼包

-define(hd_1015_charge_sale, 1015).                %% 6元直购礼包
-define(hd_91015_charge_sale, 91015).              %% 开服 6元直购礼包
-define(hd_991015_charge_sale, 991015).            %% 个人注册 6元直购礼包

-define(hd_1016_charge_sale, 1016).                %% 18元直购礼包
-define(hd_91016_charge_sale, 91016).              %% 开服 18元直购礼包
-define(hd_991016_charge_sale, 991016).            %% 个人注册 18元直购礼包

-define(hd_1017_charge_sale, 1017).                %% 98元直购礼包
-define(hd_91017_charge_sale, 91017).              %% 开服 98元直购礼包
-define(hd_991017_charge_sale, 991017).            %% 个人注册 98元直购礼包

-define(hd_1018_charge_sale, 1018).                %% 198元直购礼包
-define(hd_91018_charge_sale, 91018).              %% 开服 198元直购礼包
-define(hd_991018_charge_sale, 991018).            %% 个人注册 198元直购礼包

-define(hd_1019_charge_sale, 1019).                %% 328元直购礼包
-define(hd_91019_charge_sale, 91019).              %% 开服 328元直购礼包
-define(hd_991019_charge_sale, 991019).            %% 个人注册 328元直购礼包

-define(hd_1020_charge_sale, 1020).                %% 68元直购礼包
-define(hd_91020_charge_sale, 91020).              %% 开服 68元直购礼包
-define(hd_991020_charge_sale, 991020).            %% 个人注册 68元直购礼包

-define(hd_1021_accumulate_day, 1021).             %% 积天豪礼
-define(hd_91021_accumulate_day, 91021).           %% 开服 积天豪礼
-define(hd_991021_accumulate_day, 991021).         %% 个人注册 积天豪礼

-define(hd_1022_rmb_charge_acc, 1022).             %% RMB累充
-define(hd_91022_rmb_charge_acc, 91022).           %% 开服 RMB累充
-define(hd_991022_rmb_charge_acc, 991022).         %% 个人注册 RMB累充

-define(hd_1023_loss_gold, 1023).             %% 钻石累消
-define(hd_91023_loss_gold, 91023).           %% 开服 钻石累消
-define(hd_991023_loss_gold, 991023).         %% 个人注册 钻石累消

-define(hd_1024_charge_login, 1024).                          %% 春节登录
-define(hd_91024_charge_login, 91024).                        %% 开服 春节登录
-define(hd_991024_charge_login, 991024).                      %% 个人注册 春节登录

-define(hd_1025_charge_login, 1025).                          %% 情人节登录
-define(hd_91025_charge_login, 91025).                        %% 开服 情人节登录
-define(hd_991025_charge_login, 991025).                      %% 个人注册 情人节登录

-define(hd_1026_charge_sale, 1026).                          %% 限时礼包2
-define(hd_91026_charge_sale, 91026).                        %% 开服 限时礼包2
-define(hd_991026_charge_sale, 991026).                      %% 个人注册 限时礼包2

-define(hd_1027_charge_login, 1027).                          %% 节日登陆
-define(hd_91027_charge_login, 91027).                        %% 开服 节日登录
-define(hd_991027_charge_login, 991027).                      %% 个人注册 节日登录

-define(hd_1028_rmb_charge_acc, 1028).             %% RMB累充2
-define(hd_91028_rmb_charge_acc, 91028).           %% 开服 RMB累充2
-define(hd_991028_rmb_charge_acc, 991028).         %% 个人注册 RMB累充2

-define(hd_1029_charge_gift, 1029).                %% 新服限购
-define(hd_91029_charge_gift, 91029).              %% 开服 新服限购
-define(hd_991029_charge_gift, 991029).            %% 个人注册 新服限购

-define(hd_1030_charge_gift, 1030).                %% 51超值礼包
-define(hd_91030_charge_gift, 91030).              %% 开服 51超值礼包
-define(hd_991030_charge_gift, 991030).            %% 个人注册 51超值礼包

-define(hd_1031_charge_holy_eqm, 1031).                %% 神装商店直购
-define(hd_91031_charge_holy_eqm, 91031).              %% 开服 神装商店直购
-define(hd_991031_charge_holy_eqm, 991031).            %% 个人注册 神装商店直购

-define(hd_1032_charge_skin, 1032).                    %% 皮肤直购
-define(hd_91032_charge_skin, 91032).                  %% 开服 皮肤直购
-define(hd_991032_charge_skin, 991032).                %% 个人注册 皮肤直购

-define(hd_1033_charge_gift, 1033).                %% 51超值礼包2
-define(hd_91033_charge_gift, 91033).              %% 开服 51超值礼包2
-define(hd_991033_charge_gift, 991033).            %% 个人注册 51超值礼包2

-define(hd_1034_charge_gift, 1034).                %% 51超值礼包2
-define(hd_91034_charge_gift, 91034).              %% 开服 51超值礼包2
-define(hd_991034_charge_gift, 991034).            %% 个人注册 51超值礼包2

-define(hd_1035_charge_sale, 1035).                          %% 限时礼包2
-define(hd_91035_charge_sale, 91035).                        %% 开服 限时礼包2
-define(hd_991035_charge_sale, 991035).                      %% 个人注册 限时礼包2

-define(hd_1036_charge_checkin, 1036).                          %% 充值签到
-define(hd_91036_charge_checkin, 91036).                        %% 开服 充值签到
-define(hd_991036_charge_checkin, 991036).                      %% 个人注册 充值签到

-define(hd_1037_func_recruit, 1037).                           %% 高级召唤豪礼
-define(hd_91037_func_recruit, 91037).                         %% 开服 活动高级召唤豪礼
-define(hd_991037_func_recruit, 991037).                       %% 个人注册 活动高级召唤豪礼

-define(hd_1038_func_recruit_high, 1038).                     %% 先知召唤豪礼
-define(hd_91038_func_recruit_high, 91038).                   %% 开服 活动先知召唤豪礼
-define(hd_991038_func_recruit_high, 991038).                 %% 个人注册 活动先知召唤豪礼

-define(hd_1039_mergesrv_sale, 1039).                          %% 合服商城
-define(hd_91039_mergesrv_sale, 91039).                        %% 开服 合服商城
-define(hd_991039_mergesrv_sale, 991039).                      %% 个人注册 合服商城
-define(hd_9991039_mergesrv_sale, 9991039).                      %% 合服 合服商城

-define(hd_1040_mergesrv_login, 1040).                          %% 合服签到
-define(hd_91040_mergesrv_login, 91040).                        %% 开服 合服签到
-define(hd_991040_mergesrv_login, 991040).                      %% 个人注册 合服签到
-define(hd_9991040_mergesrv_login, 9991040).                      %% 合服 合服签到

-define(hd_1041_mergesrv_charge, 1041).             %% 合服首充
-define(hd_91041_mergesrv_charge, 91041).           %% 开服 合服首充
-define(hd_991041_mergesrv_charge, 991041).         %% 个人注册 合服首充
-define(hd_9991041_mergesrv_charge, 9991041).         %% 合服 合服首充

-define(hd_1042_charge_gift, 1042).                %% 超值礼包（支持同时配置多个）
-define(hd_91042_charge_gift, 91042).              %% 开服 超值礼包
-define(hd_991042_charge_gift, 991042).            %% 个人注册 超值礼包

-define(hd_1043_charge_gift, 1043).                %% 51超值礼包2
-define(hd_91043_charge_gift, 91043).              %% 开服 51超值礼包2
-define(hd_991043_charge_gift, 991043).            %% 个人注册 51超值礼包2

-define(hd_1045_rmb_charge_acc, 1045).             %% RMB累充3
-define(hd_91045_rmb_charge_acc, 91045).           %% 开服 RMB累充3
-define(hd_991045_rmb_charge_acc, 991045).         %% 个人注册 RMB累充3

-define(hd_1046_rmb_charge_skin_special, 1046).             %% 3-6特殊皮肤直购
-define(hd_91046_rmb_charge_skin_special, 91046).           %% 开服 3-6特殊皮肤直购
-define(hd_991046_rmb_charge_skin_special, 991046).         %% 个人注册 3-6特殊皮肤直购

-define(hd_1047_charge_rebate, 1047).                %% 元旦充值返利
-define(hd_91047_charge_rebate, 91047).              %% 开服 元旦充值返利
-define(hd_991047_charge_rebate, 991047).            %% 个人注册 元旦充值返利

-define(hd_1048_charge_sale, 1048).                          %% 限时礼包3
-define(hd_91048_charge_sale, 91048).                        %% 开服 限时礼包3
-define(hd_991048_charge_sale, 991048).                      %% 个人注册 限时礼包3

-define(hd_1049_charge_gift, 1049).                %% 超值礼包（支持同时配置多个）
-define(hd_91049_charge_gift, 91049).              %% 开服 超值礼包
-define(hd_991049_charge_gift, 991049).            %% 个人注册 超值礼包

-define(hd_1050_fire_gift, 1050).                %% 成长自选商城
-define(hd_91050_fire_gift, 91050).              %% 开服 成长自选商城
-define(hd_991050_fire_gift, 991050).            %% 个人注册 成长自选商城

-define(hd_1051_charge_gift, 1051).                %% 51超值礼包2 (支持按等级区间配置奖励)
-define(hd_91051_charge_gift, 91051).              %% 开服 51超值礼包2 (支持按等级区间配置奖励)
-define(hd_991051_charge_gift, 991051).            %% 个人注册 51超值礼包2 (支持按等级区间配置奖励)

-define(hd_1052_rmb_charge_acc, 1052).                %% 新版RMB累充
-define(hd_91052_rmb_charge_acc, 91052).              %% 开服 新版RMB累充
-define(hd_991052_rmb_charge_acc, 991052).            %% 个人注册 新版RMB累充

-define(hd_1053_new_charge_sale, 1053).                     %% 新手礼包直购商城
-define(hd_91053_new_charge_sale, 91053).                   %% 开服 新手礼包直购商城
-define(hd_991053_new_charge_sale, 991053).                 %% 个人注册 新手礼包直购商城

-define(hd_1054_rmb_charge_acc, 1054).                %% 增加50元档的新版RMB累充
-define(hd_91054_rmb_charge_acc, 91054).              %% 开服 增加50元档的新版RMB累充
-define(hd_991054_rmb_charge_acc, 991054).            %% 个人注册 增加50元档的新版RMB累充

%% 3001 - 3999 93001 - 93999 功能类
-define(hd_3001_func_boss, 3001).                %% 活动BOSS
-define(hd_93001_func_boss, 93001).              %% 开服 活动BOSS
-define(hd_993001_func_boss, 993001).            %% 个人注册 活动BOSS

-define(hd_3002_lev_gift, 3002).                %% 升级有礼
-define(hd_93002_lev_gift, 93002).              %% 开服 升级有礼
-define(hd_993002_lev_gift, 993002).            %% 个人注册 升级有礼

-define(hd_3003_func_drop, 3003).                %% 限时掉落
-define(hd_93003_func_drop, 93003).              %% 开服 限时掉落
-define(hd_993003_func_drop, 993003).            %% 个人注册 限时掉落

-define(hd_3006_func_partner, 3006).                %% 神将兑换
-define(hd_93006_func_partner, 93006).              %% 开服 神将兑换
-define(hd_993006_func_partner, 993006).            %% 个人注册 神将兑换

-define(hd_3007_func_honor, 3007).                %% 闪烁之光称号礼
-define(hd_93007_func_honor, 93007).              %% 开服 闪烁之光称号礼
-define(hd_993007_func_honor, 993007).            %% 个人注册 闪烁之光称号礼

-define(hd_3008_func_recruit, 3008).              %% 召唤福利活动
-define(hd_93008_func_recruit, 93008).            %% 开服 召唤福利活动
-define(hd_993008_func_recruit, 993008).          %% 个人注册 召唤福利活动

-define(hd_3009_func_groupon, 3009).              %% 团购活动
-define(hd_93009_func_groupon, 93009).             %% 开服 团购活动
-define(hd_993009_func_groupon, 993009).            %% 个人注册 团购活动

-define(hd_3010_func_drop, 3010).                %% 限时掉落2
-define(hd_93010_func_drop, 93010).              %% 开服 限时掉落2
-define(hd_993010_func_drop, 993010).            %% 个人注册 限时掉落2

-define(hd_3011_func_drop, 3011).                %% 限时掉落3
-define(hd_93011_func_drop, 93011).              %% 开服 限时掉落3
-define(hd_993011_func_drop, 993011).            %% 个人注册 限时掉落3

-define(hd_3012_func_drop, 3012).                %% 限时掉落4
-define(hd_93012_func_drop, 93012).              %% 开服 限时掉落4
-define(hd_993012_func_drop, 993012).            %% 个人注册 限时掉落4

-define(hd_3013_func_star_up1, 3013).             %% 融合祝福
-define(hd_93013_func_star_up1, 93013).           %% 开服 融合祝福
-define(hd_993013_func_star_up1, 993013).         %% 个人注册 融合祝福

-define(hd_3014_func_star_up2, 3014).             %% 升星有礼
-define(hd_93014_func_star_up2, 93014).           %% 开服 升星有礼
-define(hd_993014_func_star_up2, 993014).         %% 个人注册 升星有礼

-define(hd_3015_func_lantern_festival, 3015).     %% 元宵灯会
-define(hd_93015_func_lantern_festival, 93015).   %% 开服 元宵灯会
-define(hd_993015_func_lantern_festival, 993015). %% 个人注册 元宵灯会

-define(hd_3016_func_make, 3016).             %% 欢食元宵
-define(hd_93016_func_make, 93016).           %% 开服 欢食元宵
-define(hd_993016_func_make, 993016).         %% 个人注册 欢食元宵

-define(hd_3017_func_drop, 3017).                %% 限时掉落5
-define(hd_93017_func_drop, 93017).              %% 开服 限时掉落5
-define(hd_993017_func_drop, 993017).            %% 个人注册 限时掉落5

-define(hd_3018_func_lantern_adventure, 3018).     %% 元宵冒险
-define(hd_93018_func_lantern_adventure, 93018).   %% 开服 元宵冒险
-define(hd_993018_func_lantern_adventure, 993018). %% 个人注册 元宵冒险

-define(hd_3019_func_recruit, 3019).     %% 活动召唤
-define(hd_93019_func_recruit, 93019).   %% 开服 活动召唤
-define(hd_993019_func_recruit, 993019). %% 个人注册 活动召唤

-define(hd_3020_func_work_start, 3020).      %% 开工福利
-define(hd_93020_func_work_start, 93020).    %% 开服 开工福利

-define(hd_3021_func_full_reduction, 3021).     %% 限时满减活动
-define(hd_93021_func_full_reduction, 93021).     %% 开服 限时满减活动
-define(hd_993021_func_full_reduction, 993021).     %% 个人注册 限时满减活动

-define(hd_3022_func_dial, 3022).     %% 限时转盘活动
-define(hd_93022_func_dial, 93022).     %% 开服 限时满减活动
-define(hd_993022_func_dial, 993022).     %% 个人注册 限时满减活动

-define(hd_3023_func_login_activity, 3023).     %% 登陆活跃值活动
-define(hd_93023_func_login_activity, 93023).     %% 开服 登陆活跃值活动
-define(hd_993023_func_login_activity, 993023).     %% 个人注册 登陆活跃值活动

-define(hd_3024_func_break_egg, 3024).         %% 砸蛋活动
-define(hd_93024_func_break_egg, 93024).       %% 开服 砸蛋活动
-define(hd_993024_func_break_egg, 993024).     %% 个人注册 砸蛋活动

-define(hd_3025_func_break_egg, 3025).         %% 砸蛋配套领取活动
-define(hd_93025_func_break_egg, 93025).       %% 开服 砸蛋配套领取活动
-define(hd_993025_func_break_egg, 993024).     %% 个人注册 砸蛋配套领取活动

-define(hd_3026_func_star_up_specific, 3026).      %% 特定英雄升星
-define(hd_93026_func_star_up_specific, 93026).    %% 开服 特定英雄升星
-define(hd_993026_func_star_up_specific, 993026).  %% 个人注册 特定英雄升星

-define(hd_3027_func_partner_convert, 3027).      %% 限时英雄置换
-define(hd_93027_func_partner_convert, 93027).    %% 开服 限时英雄置换
-define(hd_993027_func_partner_convert, 993027).  %% 个人注册 限时英雄置换

-define(hd_3028_exchange, 3028).                  %% 杂货铺活动
-define(hd_93028_exchange, 93028).                %% 开服 杂货铺活动
-define(hd_993028_exchange, 993028).              %% 个人注册 杂货铺活动

-define(hd_3029_snatch, 3029).                  %% 勇者夺宝
-define(hd_93029_snatch, 93029).                %% 开服 勇者夺宝
-define(hd_993029_snatch, 993029).              %% 个人注册 勇者夺宝

-define(hd_3030_partner_rebirth, 3030).         %% 重生活动
-define(hd_93030_partner_rebirth, 93030).       %% 开服 重生活动
-define(hd_993030_partner_rebirth, 993030).     %% 个人注册 重生活动

-define(hd_3031_func_lantern_adventure, 3031).     %% 元宵冒险1
-define(hd_93031_func_lantern_adventure, 93031).   %% 开服 元宵冒险1
-define(hd_993031_func_lantern_adventure, 993031). %% 个人注册 元宵冒险1

-define(hd_3032_func_lantern_adventure, 3032).     %% 元宵冒险2
-define(hd_93032_func_lantern_adventure, 93032).   %% 开服 元宵冒险2
-define(hd_993032_func_lantern_adventure, 993032). %% 个人注册 元宵冒险2

-define(hd_3033_func_lantern_adventure, 3033).     %% 元宵冒险3
-define(hd_93033_func_lantern_adventure, 93033).   %% 开服 元宵冒险3
-define(hd_993033_func_lantern_adventure, 993033). %% 个人注册 元宵冒险3
-define(hd_9993033_func_lantern_adventure, 9993033). %% 合服 合服任务

-define(hd_3034_func_recruit_elite, 3034).     %% 活动精英召唤
-define(hd_93034_func_recruit_elite, 93034).   %% 开服 活动精英召唤
-define(hd_993034_func_recruit_elite, 993034). %% 个人注册 活动精英召唤

-define(hd_3035_func_predict, 3035).     %% 预言召唤-松果宝藏
-define(hd_93035_func_predict, 93035).   %% 开服 预言召唤-松果宝藏
-define(hd_993035_func_predict, 993035). %% 个人注册 预言召唤-松果宝藏

-define(hd_3036_func_skin_draw, 3036).     %% 不放回皮肤抽奖
-define(hd_93036_func_skin_draw, 93036).   %% 开服 不放回皮肤抽奖
-define(hd_993036_func_skin_draw, 993036). %% 个人注册 不放回皮肤抽奖

-define(hd_3037_func_petard, 3037).     %% 花火大会
-define(hd_93037_func_petard, 93037).   %% 开服 花火大会
-define(hd_993037_func_petard, 993037). %% 个人注册 花火大会

-define(hd_3038_advance, 3038).                      %% 活动预告
-define(hd_93038_advance, 93038).                    %% 开服 活动预告
-define(hd_993038_advance, 993038).                  %% 个人注册 活动预告

-define(hd_3039_fun_merge_goal, 3039).         %%合服目标
-define(hd_93039_fun_merge_goal, 93039).         %%开服 合服目标
-define(hd_993039_fun_merge_goal, 993039).         %%个人注册 合服目标
-define(hd_9993039_fun_merge_goal, 9993039).         %%合服 合服目标

-define(hd_3040_monopoly, 3040).                      %% 大富翁
-define(hd_93040_monopoly, 93040).                    %% 开服 大富翁
-define(hd_993040_monopoly, 993040).                  %% 个人注册 大富翁

-define(hd_3041_func_sprite_lottery, 3041).     %% 精灵抽奖
-define(hd_93041_func_sprite_lottery, 93041).   %% 开服 精灵抽奖
-define(hd_993041_func_sprite_lottery, 993041). %% 个人注册 精灵抽奖

-define(hd_3042_func_return_exchange, 3042).     %% 新版回归活动兑换商店
-define(hd_93042_func_return_exchange, 93042).   %% 开服 新版回归活动兑换商店
-define(hd_993042_func_return_exchange, 993042). %% 个人注册 新版回归活动兑换商店

-define(hd_3043_func_carnival, 3043).           %% 嘉年华
-define(hd_93043_func_carnival, 93043).           %% 开服 嘉年华
-define(hd_993043_func_carnival, 993043).           %% 个人注册 嘉年华

-define(hd_3044_func_sprite_decompound, 3044).           %% 精灵回退活动
-define(hd_93044_func_sprite_decompound, 93044).           %% 开服 精灵回退活动
-define(hd_993044_func_sprite_decompound, 993044).           %% 个人注册 精灵回退活动

-define(hd_3045_func_optional_lottery, 3045).           %% 多轮次自选不放回抽奖
-define(hd_93045_func_optional_lottery, 93045).           %% 开服 多轮次自选不放回抽奖
-define(hd_993045_func_optional_lottery, 993045).           %% 个人注册 多轮次自选不放回抽奖

-define(hd_3046_func_holiday_dog, 3046).           %% 新春锦鲤
-define(hd_93046_func_holiday_dog, 93046).           %% 开服 新春锦鲤
-define(hd_993046_func_holiday_dog, 993046).           %% 个人注册 新春锦鲤

-define(hd_3047_func_time_award, 3047).           %% 定时领奖
-define(hd_93047_func_time_award, 93047).           %% 开服 定时领奖
-define(hd_993047_func_time_award, 993047).           %% 个人注册 定时领奖

-define(hd_3048_func_h5_year, 3048).           %% 诗说平台春节h5活动
-define(hd_93048_func_h5_year, 93048).           %% 开服 诗说平台春节h5活动
-define(hd_993048_func_h5_year, 993048).           %% 个人注册 诗说平台春节h5活动

-define(hd_3049_func_valentines, 3049).           %% 情人节大作战
-define(hd_93049_func_valentines, 93049).           %% 开服 情人节大作战
-define(hd_993049_func_valentines, 993049).           %% 个人注册 情人节大作战

-define(hd_3050_func_valentine_boss, 3050).           %% 情人节Boss
-define(hd_93050_func_valentine_boss, 93050).           %% 开服 情人节Boss
-define(hd_993050_func_valentine_boss, 993050).           %% 个人注册 情人节Boss

-define(hd_3051_func_recruit_lucky, 3051).     %% 活动自选英雄召唤
-define(hd_93051_func_recruit_lucky, 93051).   %% 开服 活动自选英雄召唤
-define(hd_993051_func_recruit_lucky, 993051). %% 个人注册 活动自选英雄召唤

-define(hd_3052_func_new_week_card, 3052).     %% 开服周卡
-define(hd_93052_func_new_week_card, 93052).   %% 开服 开服周卡
-define(hd_993052_func_new_week_card, 993052). %% 个人注册 开服周卡

-define(hd_3053_func_practise_tower, 3053).           %% 新服演武
-define(hd_93053_func_practise_tower, 93053).           %% 开服 新服演武
-define(hd_993053_func_practise_tower, 993053).           %% 个人注册 新服演武

%% 7001 - 7999 97001 - 97999 排行榜类
-define(hd_7001_func_coin, 7001).                 %% 点金有礼活动
-define(hd_97001_func_coin, 97001).               %% 开服 点金有礼活动
-define(hd_997001_func_coin, 997001).             %% 个人注册 点金有礼活动

-define(hd_7002_rank_fast_combat, 7002).                 %% 快速作战活动
-define(hd_97002_rank_fast_combat, 97002).               %% 开服 快速作战活动
-define(hd_997002_rank_fast_combat, 997002).             %% 个人注册 快速作战活动

-define(hd_7003_rank_shipping, 7003).                 %% 远航成功活动
-define(hd_97003_rank_shipping, 97003).               %% 开服 远航成功活动
-define(hd_997003_rank_shipping, 997003).             %% 个人注册 远航成功活动

-define(hd_7004_rank_expedition, 7004).                 %% 远征活动
-define(hd_97004_rank_expedition, 97004).               %% 开服 远征胜利活动
-define(hd_997004_rank_expedition, 997004).             %% 个人注册 远征胜利活动

-define(hd_7005_rank_adventure, 7005).                 %% 冒险活动
-define(hd_97005_rank_adventure, 97005).               %% 开服 冒险层数活动
-define(hd_997005_rank_adventure, 997005).             %% 个人注册 冒险层数活动

-define(hd_7006_func_boss, 7006).                      %% 活动BOSS
-define(hd_97006_func_boss, 97006).                    %% 开服 活动BOSS
-define(hd_997006_func_boss, 997006).                 %% 个人注册 活动BOSS

-define(hd_7007_func_boss_new, 7007).                      %% 新版活动BOSS
-define(hd_97007_func_boss_new, 97007).                    %% 开服 新版活动BOSS
-define(hd_997007_func_boss_new, 997007).                  %% 个人注册 新版活动BOSS

-define(hd_7008_func_term_begins, 7008).                      %% 开学副本
-define(hd_97008_func_term_begins, 97008).                    %% 开服 开学副本
-define(hd_997008_func_term_begins, 997008).                  %% 个人注册 开学副本

-define(hd_7009_rank_secret_dun, 7009).                 %% 位面迷踪排行榜
-define(hd_97009_rank_secret_dun, 97009).               %% 开服 位面迷踪排行榜
-define(hd_997009_rank_secret_dun, 997009).             %% 个人注册 位面迷踪排行榜

-define(hd_7010_nian, 7010).                             %% 年兽
-define(hd_97010_nian, 97010).                           %% 开服 年兽
-define(hd_997010_nian, 997010).                         %% 个人注册 年兽


%% 8001-8999 * 描述展示类，没有奖励操作的
-define(hd_8001_charge, 8001).                      %% 充值跳转
-define(hd_98001_charge, 98001).                    %% 开服 充值跳转
-define(hd_998001_charge, 998001).                  %% 个人注册 充值跳转


%% 综合面板要过滤的id
-define(id_list_filter_show, [
    ?hd_1011_charge_login, ?hd_91011_charge_login, ?hd_991011_charge_login,
    ?hd_1014_charge_sale_star, ?hd_91014_charge_sale_star, ?hd_991014_charge_sale_star,
    ?hd_1015_charge_sale, ?hd_91015_charge_sale, ?hd_991015_charge_sale,
    ?hd_1016_charge_sale, ?hd_91016_charge_sale, ?hd_991016_charge_sale,
    ?hd_1017_charge_sale, ?hd_91017_charge_sale, ?hd_991017_charge_sale,
    ?hd_1018_charge_sale, ?hd_91018_charge_sale, ?hd_991018_charge_sale,
    ?hd_1019_charge_sale, ?hd_91019_charge_sale, ?hd_991019_charge_sale,
    ?hd_1020_charge_sale, ?hd_91020_charge_sale, ?hd_991020_charge_sale,
    ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
    ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
    ?hd_1029_charge_gift,  ?hd_91029_charge_gift,  ?hd_991029_charge_gift,
    ?hd_3040_monopoly,    ?hd_93040_monopoly,   ?hd_993040_monopoly,
%%    ?hd_1006_charge_sale,    ?hd_91006_charge_sale,   ?hd_991006_charge_sale,
    ?hd_1031_charge_holy_eqm,    ?hd_91031_charge_holy_eqm,   ?hd_991031_charge_holy_eqm,
    ?hd_7004_rank_expedition,    ?hd_97004_rank_expedition,   ?hd_997004_rank_expedition,
    ?hd_3047_func_time_award,    ?hd_93047_func_time_award,   ?hd_993047_func_time_award,
    ?hd_7010_nian,               ?hd_97010_nian,                ?hd_997010_nian
]).

%% 需要在界面上永久显示的排行榜活动
-define(id_list_forever_show_in_ui, [
]).

%% 奖励要过滤的id
-define(id_list_filter_reward, [
    ?hd_1011_charge_login, ?hd_91011_charge_login, ?hd_991011_charge_login,
    ?hd_1024_charge_login,  ?hd_91024_charge_login,  ?hd_991024_charge_login,
    ?hd_1025_charge_login,  ?hd_91025_charge_login,  ?hd_991025_charge_login,
    ?hd_1029_charge_gift,  ?hd_91029_charge_gift,  ?hd_991029_charge_gift
]).

%% 已领取所有奖励的活动不显示
-define(id_list_filter_gain, [
    ?hd_1003_charge_invest, ?hd_91003_charge_invest, ?hd_991003_charge_invest,
    ?hd_1008_charge_fund, ?hd_91008_charge_fund, ?hd_991008_charge_fund,
    ?hd_1014_charge_sale_star, ?hd_91014_charge_sale_star, ?hd_991014_charge_sale_star,
    ?hd_1015_charge_sale, ?hd_91015_charge_sale, ?hd_991015_charge_sale,
    ?hd_1016_charge_sale, ?hd_91016_charge_sale, ?hd_991016_charge_sale,
    ?hd_1017_charge_sale, ?hd_91017_charge_sale, ?hd_991017_charge_sale,
    ?hd_1018_charge_sale, ?hd_91018_charge_sale, ?hd_991018_charge_sale,
    ?hd_1019_charge_sale, ?hd_91019_charge_sale, ?hd_991019_charge_sale,
    ?hd_1020_charge_sale, ?hd_91020_charge_sale, ?hd_991020_charge_sale,
    ?hd_1046_rmb_charge_skin_special, ?hd_91046_rmb_charge_skin_special, ?hd_991046_rmb_charge_skin_special
]).

%% 账号白名单才会显示的活动
-define(id_list_filter_white_acc, [
%%    ?hd_3048_func_h5_year, ?hd_93048_func_h5_year, ?hd_993048_func_h5_year
]).

%% 额外掉落的活动id
-define(id_list_other_drop, [
    ?hd_3003_func_drop, ?hd_93003_func_drop, ?hd_993003_func_drop
    ,?hd_3010_func_drop, ?hd_93010_func_drop, ?hd_993010_func_drop
    ,?hd_3011_func_drop, ?hd_93011_func_drop, ?hd_993011_func_drop
    ,?hd_3012_func_drop, ?hd_93012_func_drop, ?hd_993012_func_drop
    ,?hd_3017_func_drop, ?hd_93017_func_drop, ?hd_993017_func_drop
]).

%% 总活动信息
-record(holiday_total, {
    %% 总活动ID
    id = 0           :: non_neg_integer()
    %% 总活动名称
    ,name = <<>>     :: bitstring()
    %% 总活动图标
    ,icon_id = 0     :: non_neg_integer()
    %% 活动开始时间
    ,start_time = 0  :: non_neg_integer()
    %% 活动结束时间
    ,end_time = 0    :: non_neg_integer()
    %% 活动状态
    ,status = 0      :: non_neg_integer()
    %% 开服多少天后起作用
    ,open_day = 0    :: non_neg_integer()
    %% 合服多少天后起作用
    ,merge_day = 0   :: non_neg_integer()
    %% 是否打开活动界面
    ,is_show = 0     :: 0..1
    %% 活动类型
    ,type = 0        :: 0..2
}).

%% 子活动数据
-record(holiday, {
    %% 子活动ID
    camp_id = 0        :: non_neg_integer()
    %% 总活动ID
    ,total_id = 0      :: non_neg_integer()
    %% 活动基础ID
    ,bid = 0           :: non_neg_integer()
    %% 类型基本ID
    ,tbid = 0          :: non_neg_integer()
     %% 客户端活动类型
    ,cli_type = 0      :: non_neg_integer()
     %% 客户端活动类型名称
    ,cli_type_name = <<>>:: binary()
    %% 开始时间
    ,start_time = 0    :: non_neg_integer()
    %% 结束时间
    ,end_time = 0      :: non_neg_integer()
    %% 开放条件#condition{}
    ,condition = []
    %% 活动类型
    ,type = 0          :: 0..2
    %% 子活动标题
    ,title = <<>>      :: bitstring()
    %% 子活动标题2
    ,title2 = <<>>     :: bitstring()
    %% 主城图标
    ,main_ico = 0       :: pos_integer() | tuple()
    %% 子活动图标
    ,ico = <<>>        :: bitstring()
    %% 子活动图标类型
    ,type_ico = 0      :: non_neg_integer()
    %% 横幅图片
    ,top_banner = <<>> :: bitstring()
    %% 规则描述
    ,rule_str = <<>>   :: bitstring()
    %% 活动时间
    ,time_str = <<>>   :: bitstring()
    %% 提示
    ,bottom_alert = <<>> :: bitstring()
    %% 排序
    ,sort_val = 0       :: non_neg_integer()
    %% 奖励标题
    ,reward_title = <<>> :: bitstring()
    %%
    ,aim_title = <<>>    :: bitstring()
    %% 奖励
    ,reward = []         :: list()
    %% 物品特效
    ,item_effect = []    :: list()
    %% 邮件标题
    ,mail_subject = <<>> :: bitstring()
    %% 邮件内容
    ,mail_content = <<>> :: bitstring()
    %% 客户端奖励
    ,cli_reward = <<>>   :: bitstring()
    %% 面板类型
    ,panel_type = 0      :: non_neg_integer()
    %% 开服多少天后起作用
    ,open_day = 0        :: non_neg_integer()
    %% 开服多少天后的服才开启
    ,open_day_min = 0    :: non_neg_integer()
    %% 开服多少天后的服不开启
    ,open_day_max = 0    :: non_neg_integer()
    %% 合服多少天后起作用
    ,merge_day = 0       :: non_neg_integer()
    %% 处理奖励显示过滤
    ,process_show_reward = 0 :: non_neg_integer()
    %% 平台列表
    ,platform_id = []    :: list()
    %% 黑名单平台
    ,platform_exclude_id = [] :: list()
    %% 屏蔽服务器列表
    ,hide_srv_ids = []
    %% 不显示的渠道
    ,channel_ban = <<>>   :: bitstring()
}).
