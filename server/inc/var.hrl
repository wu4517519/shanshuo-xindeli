%%----------------------------------------------------
%% 累计变量 只累计不清空
%% 天变量 每天0点一清
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(VAR_VER, 3).

%% 天变量类型(1-499)
-define(var_day_gift, 1).                       %% 礼包每天开启数量限制
-define(var_day_exchange, 9).                   %% 积分商城每日购买限制
-define(var_day_exchange_half, 16).             %% 体力每日半价
-define(var_day_guild_mem_red_packet_send, 20). %% 联盟红包发送次数
-define(var_day_guild_mem_red_packet_recv, 21). %% 联盟红包接收次数
-define(var_day_charge, 27).                    %% 今日充值次数
-define(var_day_login_days, 28).                %% 七日登录登录最大天数
-define(var_day_day_goals_day_charge, 30).      %% 七日目标天充值总数（累计）
-define(var_day_one_senior_summon , 34).        %% 神器一次高级铸造的次数
-define(var_day_month_card, 35).                %% 月卡奖励
-define(var_day_hd_1005_charge_acc, 36).        %% 每日累充活动
-define(var_day_dial_count, 37).                %% 转盘活动抽中各奖励id的次数 [{奖励ID, 累计抽中次数}|...]
-define(var_day_partner_login, 38).             %% 节日登陆活动是否已领
-define(var_day_assets, 39).                    %% 天数值资产
-define(var_day_guild_dun_count, 40).           %% 联盟副本剩余挑战次数
-define(var_day_guild_dun_combat, 41).          %% 联盟副本已挑战的副本
-define(var_day_guild_dun_buy_count, 42).       %% 联盟副本购买挑战次数
-define(var_day_activity_box, 43).              %% 活跃度宝箱
-define(var_day_hd_1021_accumulate_day, 44).    %% 积天豪礼活动
-define(var_day_month_card_ext_reward, 45).     %% 月卡额外奖励
-define(var_day_day_gift_is_gain, 46).          %% 每日礼包是否领取
-define(var_day_day_guild_donate, 47).          %% 每天捐献信息
-define(var_day_day_guild_donate_exp_box, 48).  %% 已领取的联盟捐献进度宝箱
-define(var_day_dungeon_fast_combat, 49).     %% 快速战斗（普通）
-define(var_day_dungeon_fast_combat_by_privilege, 50).     %% 快速作战（特权）
-define(var_day_dungeon_fast_combat_free, 51).     %% 快速作战(免费次数)
-define(var_day_exhcange_ref_count, 52).      %% 神秘商城刷新次数
-define(var_day_soul_ref_count, 53).          %% 将魂商城刷新次数
-define(var_day_dial_ref_count, 54).          %% 探宝商城刷新次数
-define(var_day_friend_present_max, 55).      %% 好友每日赠送/领取总次数
-define(var_day_friend_present, 56).          %% 好友赠送体力次数
-define(var_day_friend_partner, 57).          %% 好友助阵次数
-define(var_day_replay_like, 58).                  %% 录像点赞
-define(var_day_partner_login_2, 59).         %% 春节节日登陆活动是否已领
-define(var_day_partner_login_3, 60).         %% 情人节节日登陆活动是否已领
-define(var_day_dungeon_fast_combat_by_holiday, 61).  %% 快速作战(活动次数)
-define(var_day_star_tower_combat_count, 62).   %% 星命塔剩余挑战次数
-define(var_day_star_tower_buy_count, 63).      %% 星命塔购买挑战次数
-define(var_day_guild_dun_buy_count_list, 64).       %% 联盟副本购买挑战次数
-define(var_day_guild_dun_count_list, 65).           %% 联盟副本剩余挑战次数
-define(var_day_holiday_make_buy_count, 66).         %% 欢乐元宵活动购买挑战次数
-define(var_day_holiday_make_combat_count, 67).      %% 欢乐元宵活动剩余挑战次数
-define(var_day_holiday_recruit_free_count, 68).     %% 活动召唤已用免费次数
-define(var_day_skill_ref_count, 69).               %% 技能商城刷新次数
-define(var_day_skill_ref_free_count, 70).          %% 技能商城免费刷新次数
-define(var_day_guild_dun_kill_mail, 71).          %% 联盟副本击杀奖励获取次数
-define(var_day_report_role_id, 72).                %% 本日举报名单
-define(var_day_dial_free, 73).                         %% 活动转盘免费次数
-define(var_day_holiday_login_activity_buy, 74).    %% 登陆活跃度活动购买次数
-define(var_day_holiday_break_egg_free, 75).        %% 活动砸蛋免费次数
-define(var_day_holiday_first_login_red_point, 76). %% 活动首次登陆红点
-define(var_day_first_login_red_point, 77).         %% 功能首次登陆红点
-define(var_day_hd_1029_point, 78).             %% 新服限购红点
-define(var_day_holy_eqm_lottery_free_times, 79).  %% 神装抽奖库的免费次数
-define(var_day_holy_eqm_lottery_free_count, 80).  %% 神装抽奖库的免费次数
-define(var_day_arena_cluster_ref_count, 81).               %% 技能商城刷新次数
-define(var_day_hd_1036_charge_checkin_supply, 82).   %% 充值签到活动1036，今日是否已补领
-define(var_day_holiday_war_order_pop, 83).        %% 战令今日是否弹窗
-define(var_day_arena_champion_guess_win_count, 84).        %% 冠军赛本轮赛季累计竞猜连胜次数
-define(var_day_guild_send_mail_num, 85).        %% 公会邮件发送次数
-define(var_day_hd_1036_charge_checkin_charge, 86).  %% 充值签到活动1036，今日是否已充值
-define(var_day_hd_return_sign, 87).                 %% 回归签到红点
-define(var_day_hd_return_sign_login, 88).                 %% 回归签到登录
-define(var_day_hd_return_sign_buy, 89).                 %% 回归活动-超值特惠红点
-define(var_day_hd_7001_rank_coin, 90).                  %% 记录点金排行活动每天的次数
-define(var_day_hd_7002_fast_combat, 91).                %% 记录快速作战活动每天的次数
-define(var_day_hd_7003_rank_shipping, 92).              %% 记录远航排行活动每天的点击次数
-define(var_day_role_auth_out_time, 93).              %% 记录防沉迷总离线时间
-define(var_day_role_auth_desc_exp, 94).              %% 记录防沉迷经验衰减 (千分比)
-define(var_day_holiday_recruit_elite_free_count, 95).     %% 活动精英召唤已用免费次数
-define(var_day_home_ref_count, 96).                  %% 家园商店刷新次数
-define(var_day_partner_star_point, 97).                  %% 融合升星是否红点
-define(var_day_holiday_predict_type_1, 98).          %% 幸运松果刷新次数
-define(var_day_holiday_predict_type_2, 99).          %% 豪华松果刷新次数
-define(var_day_holiday_predict_login, 100).          %% 松果宝藏登陆
-define(var_day_holiday_predict_open_1, 103).          %% 幸运松果打开状态
-define(var_day_holiday_predict_open_2, 104).          %% 豪华松果打开状态
-define(var_day_first_adventure_mine, 105).            %% 今日是否点开矿战
-define(var_day_partner_resonate_mum, 106).            %% 今日赋能次数
-define(var_day_guild_marketplace_time, 107).           %% 今日向公会宝库售卖次数
-define(var_day_worship_monopoly_dungeons, 108).  %% 圣夜奇境boss膜拜信息
-define(var_day_holiday_sprite_lottery_count, 109).     %% 精灵抽奖活动已用免费次数
-define(var_day_is_first_online, 110).     %% 是否第一次在线（包括登录和离线）
-define(var_day_arena_elite_war_order_pop, 111).        %% 段位赛战令今日是否弹窗
-define(var_day_guild_marketplace_buy, 112).        %% 公会宝库每日限购
-define(var_day_hd_return_new_login, 113).                 %% 新版回归活动登录
-define(var_day_req_add_friend_by_emulator, 114).    %% 使用模拟器增加好友
-define(var_day_optional_lottery_point, 115).    %% 多轮不放回抽奖红点
-define(var_day_optional_lottery_time, 116).    %% 多轮不放回抽奖每日钻石兑换次数
-define(var_day_lucky_dog_point, 117).    %% 多轮不放回抽奖红点
-define(var_day_holiday_nian_red_packet, 118).    %% 年兽活动每日已红包数量
-define(var_day_award_time_flag, 119).    %% 定时领奖今日是否已领取
-define(var_day_optional_lottery_original_time, 120).    %% 多轮不放回抽奖每日原价钻石兑换次数
-define(var_day_holiday_nian_log, 121).    %% 年兽活动每日上报日志
-define(var_day_partner_num_log_flag, 122).    %% 伙伴数量日志今日是否已上传
-define(var_day_holiday_nian_log_monster, 123).    %% 年兽活动大年兽日志
-define(var_day_partner_skins_log, 124).           %% 伙伴皮肤上报
-define(var_day_holiday_valentines_login, 125).    %% 情人节活动登录
-define(var_day_partner_rand_push, 126).           %% 英雄今日是否已上报随机库数据
-define(var_day_planes_war_order_pop, 127).        %% 位面战令今日是否弹窗
-define(var_day_holiday_new_war_order_pop, 128).        %% 新版战令今日是否弹窗
-define(var_day_sprite_lottery_all_count, 129).     %% 精灵抽奖活动今日抽取总次数
-define(var_day_holy_eqm_lottery_all_count, 130).     %% 神装抽奖活动今日抽取总次数
-define(var_day_face_report_role_id, 131).                %% 头像举报名单
-define(var_day_holiday_recruit_lucky_free_count, 132).     %% 活动自选英雄召唤已用免费次数
-define(var_day_log_group_power_partner_star1, 133).     %% 成长日志今日是否已上传
-define(var_day_log_group_power_partner_star2, 134).     %% 成长日志今日是否已上传
-define(var_day_log_group_power_partner_star3, 135).     %% 成长日志今日是否已上传
-define(var_day_log_group_power_partner_star4, 136).     %% 成长日志今日是否已上传
-define(var_day_log_group_power_holy_eqm, 137).          %% 成长日志今日是否已上传
-define(var_day_log_group_power_sprite_tree, 138).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_sprite, 139).            %% 成长日志今日是否已上传
-define(var_day_log_group_power_partner_eqm, 140).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_halidom, 141).           %% 成长日志今日是否已上传
-define(var_day_log_group_power_partner_artifact, 142).  %% 成长日志今日是否已上传
-define(var_day_log_group_power_hallows_lev, 143).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_guild_skill, 144).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_assets_gold, 145).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_assets_coin, 146).       %% 成长日志今日是否已上传
-define(var_day_log_group_power_item_recruit_high, 147). %% 成长日志今日是否已上传
-define(var_day_log_group_power_item_recruit, 148).      %% 成长日志今日是否已上传
-define(var_day_endless_employ_friend_point, 149).     %% 无尽试练送友情点
-define(var_day_holiday_role_push_count, 150).          %% 活动登录推送页推送次数
-define(var_day_partner_reborn_num, 151).               %% 英雄重生次数
-define(var_day_holiday_new_week_card_login, 152).    %% 开服周卡登录
-define(var_day_holiday_arena_team_buy_count, 153).          %% 活动组队竞技场今日已买次数
-define(var_day_log_group_power_assets_guild, 154).       %% 成长日志今日是否已上传
-define(var_day_log_holiday_arena_team_enter, 155).       %% 活动组队竞技场今日日志上报详情 []
-define(var_day_log_dungeon_heaven_login, 156).       %% 天界副本今日日志是否上报 0
-define(var_day_join_log_guild_break_skill, 157).       %% 公会突破技能每日参与日志
-define(var_day_open_recruit_high, 158).       %% 是否打开过先知水晶
-define(var_day_log_group_power_assets_guild_break_skill, 159).       %% 成长日志今日是否已上传
-define(var_day_log_holiday_practise_tower_log, 160).       %% 英灵武神殿的日志
-define(var_day_log_group_power_holiday_practise_tower, 161).       %% 英灵武神殿成长日志
-define(var_day_red_point, 162).                       %% 红点系列


%% 每天5点重置变量(501-999)
-define(var_day_five_activity_box, 501).            %% 活跃度宝箱
-define(var_day_five_exchange_buy, 511).            %% 积分商城每日
-define(var_day_five_friend_present, 512).          %% 好友赠送体力次数
-define(var_day_five_friend_partner, 513).          %% 好友助阵次数
-define(var_day_five_friend_present_max, 514).      %% 好友每日赠送/领取总次数
-define(var_day_five_exhcange_ref_count, 523).      %% 神秘商城刷新次数
-define(var_day_five_soul_ref_count, 525).          %% 将魂商城刷新次数
-define(var_day_five_guild_donate, 547).            %% 每天捐献信息
-define(var_day_five_exchange_artifact_ref_free, 554). %% 神器商店免费刷新
-define(var_day_five_exchange_artifact_ref, 555).   %% 神器商店刷新
-define(var_day_five_dungeon_fast_combat, 556).     %% 快速战斗（普通）
-define(var_day_five_worship,  557).                %% 膜拜信息
-define(var_day_five_recruit_used_free_times, 558).  %% 伙伴召唤单抽使用的免费次数
-define(var_day_five_recruit_used_coin_times, 559).  %% 伙伴召唤单抽使用的金币次数
-define(var_day_five_star_tower_combat_count, 560).  %% 星命塔剩余挑战次数
-define(var_day_five_star_tower_buy_count, 561).     %% 星命塔购买挑战次数
-define(var_day_five_market_gold_buy, 562).          %% 金币商城每日购买
-define(var_day_five_wish_hero_soul, 563).           %% 神格许愿每日次数
-define(var_day_five_guild_dun_count, 564).          %% 联盟副本剩余挑战次数
%%-define(var_day_five_guild_dun_box_award, 565).      %% 联盟副本宝箱领取
-define(var_day_five_guild_dun_buy_count, 566).      %% 联盟副本购买挑战次数
-define(var_day_five_guild_dun_combat, 567).         %% 联盟副本已挑战的副本
-define(var_day_five_adventure_energy, 568).         %% 冒险情报兑换
-define(var_day_five_star_ref_count, 569).           %% 星命商城刷新次数
-define(var_day_five_guild_shipping_buy_order, 570). %% 联盟远航购买订单
-define(var_day_five_guild_shipping_speedup, 571).   %% 联盟远航互助加速
-define(var_day_five_guild_shipping_help, 572).      %% 联盟远航求助
-define(var_day_five_guild_shipping_donate, 573).    %% 联盟远航捐赠
-define(var_day_five_recruit_share, 574).            %% 召唤每日分享
-define(var_day_five_guild_donate_exp_box, 575).     %% 已领取的联盟捐献进度宝箱
-define(var_day_five_soul_ref_free, 576).            %% 神秘商店免费刷新次数
-define(var_day_five_dungeon_auto, 577).             %% 副本扫荡次
%%-define(var_day_five_escort_count, 578).             %% 护送已派遣次数
%%-define(var_day_five_escort_plunder_count, 579).     %% 护送已掠夺次数
%%-define(var_day_five_escort_atk_count, 580).         %% 护送已复仇次数
%%-define(var_day_five_escort_help_count, 581).        %% 护送已求助次数
%%-define(var_day_five_escort_do_help_count, 582).     %% 护送已帮助次数
-define(var_day_five_guild_shipping_refresh, 583).  %% 联盟远航刷新订单
-define(var_day_five_auth_adult_desc_exp, 584).     %% 防沉迷经验衰减
-define(var_day_five_guild_shipping_day_sail, 585).  %% 联盟远航每日已经次数
-define(var_day_five_worship_zs_war,  586).          %% 众神战场膜拜信息
-define(var_day_five_worshiped_zs_war,  587).        %% 众神战场被膜拜信息
-define(var_day_five_worship_guild_dun,  588).       %% 联盟副本膜拜信息
-define(var_day_five_plunder_help_combat,  589).     %% 每天掠夺帮助次数
-define(var_day_five_boss_hook, 590).                %% 个人boss扫荡
-define(var_day_five_plunder_help,  591).            %% 每天掠夺发起帮助次数
-define(var_day_five_guild_shipping_ask, 592).       %% 联盟远航每日求助次数
-define(var_day_five_dungeon_fast_combat_by_world_lev, 593). %% 快速用战（世界等级）
-define(var_day_five_primus_cnum, 594).               %% 最强仙尊-神殿 挑战次数
-define(var_day_five_dungeon_fast_combat_by_privilege, 595).  %% 快速作战（特权）
-define(var_day_five_dungeon_fast_combat_free, 596).   %% 快速作战(免费次数)
-define(var_day_five_dial_ref_count, 597).            %% 探宝商城刷新次数
-define(var_day_five_worship_cluster_champion, 598).  %% 周冠军赛膜拜信息
-define(var_day_five_worship_peak_champion, 599).  %% 巅峰冠军赛膜拜信息

%% 周变量(1001 - 1499)
-define(var_week_exchange, 1001).        %% 积分商城每周购买次数
-define(var_week_market_gold_buy, 1005). %% 金币商城每周购买

%% 月变量(1501 - 1999)
-define(var_month_exchange, 1501).        %% 积分商城每月购买次数

%% 累计变量类型(2001 - 2999)
-define(var_gift, 2001).      %% 礼包开启次数
-define(var_gift_must, 2002). %% 礼包必出次数限制
-define(var_partner_comment, 2027).   %% 伙伴评论
-define(var_partner_comment_like, 2028).   %% 伙伴评论是否点过赞或差评
-define(var_gift_max_out, 2034).           %% 礼包最大出现次数
-define(var_gift_num, 2035).               %% 礼包开启次数
-define(var_artifact_summon_common, 2041). %% 神器普通铸造次数
-define(var_artifact_summon_senior, 2042). %% 神器高级铸造次数
-define(var_feat_point, 2043).             %%累计获得的成就点
-define(var_loss_assets, 2047).            %%资产消耗
-define(var_eqm_wash_attr,2048).           %%洗炼的最大属性
-define(var_adventure_room, 2050).         %%神界冒险共探索房间数
-define(var_time_reward, 2051).            %% 时间福利信息
-define(var_artifact_compound, 2052).      %% 符文合成次数
-define(var_dial_count, 2053).             %% 活动转盘计数
-define(var_arena_champion_guess_win_count, 2054).    %% 冠军赛累计竞猜连胜次数
-define(var_arena_elite_win_count, 2055).    %% 段位赛连胜次数
-define(var_rainbow_artifact_ref_count, 2056).    %% 符文重铸次数(跟随符文种类）
-define(var_holiday_predict_buy_count_1, 2057).          %% 幸运松果购买次数
-define(var_holiday_predict_buy_count_2, 2058).          %% 豪华松果购买次数
-define(var_arena_cluster_is_auto, 2059).          %% 跨服竞技场是否跳过
-define(var_holiday_return_new_first_charge, 2060).          %% 是否回归期间首次充值
-define(var_holiday_charge_reset_flag, 2061).          %% 春节限购重置周期内是否判断过开启
-define(var_holiday_valentines_repair_flag, 2062).          %% 情人节活动bug修复处理标识
-define(var_fire_first_dungeon_heaven_flag, 2063).          %% 首次开启神装副本时是否触发个推触发礼包判断

%% 其它(3001 - 3999)
-define(var_notice_board, 3003).           %% 通知
-define(var_gmail, 3004).                  %% 全服邮件
-define(var_guild_red_packet, 3005).       %% 联盟红包
-define(var_holiday_download_award, 3007).      %% 边玩边下活动领奖
-define(var_other_bind_phone, 3010).            %% 手机绑定活动领奖
-define(var_exchange, 3014).                    %% 商城玩家购买限制
-define(var_other_charge_return, 3016).         %% 回归返利 
-define(var_other_exchange_artifact, 3018).     %% 神器商店
-define(var_other_auto_sell_eqm, 3019).         %% 自动出售装备
-define(var_other_item_extra_star_init, 3021).  %% 装备星数初始化
-define(var_other_recruit_share, 3022).         %% 召唤首次分享
-define(var_other_guild_shipping_ref_time, 3023).       %% 联盟远航订单下次刷新时间
-define(var_other_arena_best_rank, 3024).       %% 竞技场最佳排名
-define(var_first_gift_ref_time, 3025).          %%首充礼包下次刷新时间
-define(var_other_first_fast_combat, 3026).      %%首次快速作战免费
-define(var_other_champion_top_three, 3027).     %% 冠军赛前三名弹窗
-define(var_other_role_auth_adult, 3028).        %% 防沉迷标识
-define(var_other_role_compensate, 3029).        %% 补偿方案
-define(var_other_first_gift_package, 3030).     %% 首充档位ID
-define(var_other_first_gift_change, 3031).      %% 首充选择的英雄ID
-define(var_other_auto_pk, 3032).                %% 自动PK状态
-define(var_other_star_multiple, 3033).          %% 星命精华倍增
-define(var_other_cluster_loss_gold, 3034).      %% 跨服排行消耗钻石量
-define(var_other_cluster_recruit, 3035).        %% 跨服排行召唤次数
-define(var_other_cluster_divination, 3036).     %% 跨服排行观星次数
-define(var_other_gemstone_bug, 3037).           %% 宝石bug修复情况
-define(var_other_primus_cd, 3038).              %% 最强仙尊-神殿 CD时间
-define(var_other_five_guidance, 3039).           %% 软引导
-define(var_other_free_recruit, 3040).           %% 召唤免费
-define(var_other_is_show_vip, 3041).            %% 聊天是否隐藏VIP
-define(var_other_is_first_hallows, 3042).       %% 是否打开过圣器界面
-define(var_other_is_first_get_privilege, 3043). %% 内测期间领取特权，上线时需要删除
-define(var_other_partner_artifact_lucky, 3044). %% 神器合成幸运值
-define(var_other_wechat_reward, 3045). %% 神器合成幸运值
-define(var_other_is_change_sky_ladder, 3046). %% 是否改变天梯版本
-define(var_other_is_compensate_day_goals, 3047). %% 是否已补偿新版七日目标
-define(var_other_is_first_return_guild_skill, 3048).  %% 是否首次重置联盟技能
-define(var_other_play_video, 3049).              %% 是否通知过播放视频
-define(var_other_is_repair_hd_3028, 3050).       %% 是否已修复3028的活动
-define(var_other_element_temple_pass, 3051).     %% 元素神殿最高通关信息()
-define(var_other_guild_dun_count_list, 3052).           %% 联盟副本挑战次数
-define(var_other_holiday_boss_new_ver, 3053).     %% 试炼之境次数统一
-define(var_other_best_power_formations, 3054).    %% 最强阵容
-define(var_other_is_rebirth_phoenix, 3055).       %% 是否已赠送回归凤凰的魂石
-define(var_other_room_feat_is_put, 3056).       %% 是否已点击了指定隐藏成就
-define(var_other_cluster_champion_top_three, 3057).     %% 跨服冠军赛前三名弹窗
-define(var_other_holiday_term_begins_loss, 3058).   %% 开学季副本BOSS是否已失去
-define(var_other_guild_secret_progress_reward, 3059).       %% 公会秘境阶段奖励 {公会id, 该公会已挑战的次数, 已领取过的阶段序号列表}
-define(var_other_guild_secret_push, 3060).                  %% 公会秘境阶段26807推送情况{公会id, 该公会已挑战的次数, 是否推送过}
-define(var_other_guild_secret_time_over, 3061).                  %% 公会秘境次数 （已废弃）
-define(var_other_guild_secret_ban, 3062).                   %% 公会秘境禁止打的Boss {公会id, 该公会已挑战的次数}
-define(var_other_guild_secret_time, 3063).                  %% 公会秘境次数 {公会id, 该公会已挑战的次数, 已挑战次数, 已购买次数, 上一次伤害量, 上次刷新次数的时间戳}
-define(var_other_must_five_star_time, 3064).                  %% 高级召唤初始十次内必出五星剩余次数
-define(var_other_must_five, 3065).                  %% 是否第一次高级召唤
-define(var_other_shipping_monitoring, 3066).        %% 远航监控数据
-define(var_other_merge_ver, 3067).       %% 合服版本信息
-define(var_other_holiday_merge_ver, 3068).       %% 合服活动版本信息
-define(var_other_arena_team_mail, 3069).       %% 组队竞技场邮件补发
-define(var_other_monopoly_maps_fist, 3070).       %% 大富翁第一次对话
-define(var_other_monopoly_exchange_return, 3071).       %% 返还南瓜机
-define(var_other_monopoly_maps_repair, 3072).       %% 修复大富翁地图重叠问题 2019.11.7
-define(var_other_month_fund_red_point, 3073).       %% 基金红点
-define(var_other_role_auth_award, 3074).        %% 防沉迷奖励是否已领取
-define(var_other_hd_7004_2019_12_17, 3075).        %% 远征活动变更结算处理
-define(var_other_secret_dun_repair, 3076).       %% 强制重置1到6服位面数据 2019.12.19
-define(var_other_quest_7004_2019_12_19, 3077).       %% 任务修正补偿次数
-define(var_other_day_goals_quest, 3078).       %% 任务七日目标新旧版本混乱
-define(var_other_role_auth_award2, 3079).        %% 防沉迷奖励是否已领取
-define(var_other_secret_dun_repair2, 3080).       %% 重置全服位面数据 2019.12.20
-define(var_other_secret_dun_last_update_time, 3081).       %% 玩家上一次重置位面的时间戳
-define(var_other_emulator_guild_flag, 3082).       %% 使用模拟器登录后的改宣言限制时间
-define(var_other_secret_dun_drama, 3083).       %% 是否进入过位面 用于新手引导
-define(var_other_role_auth_visitors, 3084).       %% 是否游客模式
-define(var_other_optional_lottery, 3085).       %% 是否正在开启开启多轮不放回抽奖（日志用）
-define(var_other_feedback_id, 3086).       %% 当前反馈id
-define(var_other_role_log_power, 3087).       %% 战力日志是否已上传过
-define(var_other_adventure_mine_mail, 3088).  %% 矿战邮件结算
-define(var_other_resonate_max_star, 3089).       %% 石碑等级变更导致关闭瞬间的上阵星数
-define(var_other_star_tower_repair_reward_num, 3090).    %% 塔奖励补尝 数量
-define(var_other_star_tower_repair_reward_flag, 3091).   %% 塔奖励补尝 标识
-define(var_other_is_rebirth_phoenix_pan, 3092).       %% 是否已赠送回归潘的魂石
-define(var_other_is_rebirth_phoenix_pan_join, 3093).       %% 潘重生活动是否符合参与条件
-define(var_other_planes_last_update_time, 3094).       %% 玩家上一次重置位面改版的时间戳
-define(var_other_planes_drama, 3095).                    %% 是否进入过位面改版 用于新手引导
-define(var_other_hd_7009_2020_02_18, 3096).        %% 位面谜踪活动变更结算处理
-define(var_other_planes_init_item, 3097).        %% 位面改版第一次送永恒晶石
-define(var_other_partner_rand_push, 3098).       %% 英雄今日是否已上报随机库数据
-define(var_other_formation_role_push, 3099).     %% 角色阵法英雄
-define(var_other_sprite_hatch_award, 3100).        %% 是否已补发灵窝补偿奖励
-define(var_other_sprite_tree_power_log, 3101).        %% 精灵战力上报
-define(var_other_holy_eqm_first_open, 3102).        %% 神装第一次开启
%%-define(var_other_planes_repair, 3103).              %% 手动重置改版位面数据 2020.3.3
-define(var_other_face_upload_cd_time, 3104).        %% 上传头像CD时间
-define(var_other_new_war_order_reissue, 3105).        %% 2020/3/4之前激活新战令的玩家补发头像框
-define(var_other_holy_eqm_del_2020_3_5, 3106).        %% 2020/3/5神装抽奖Bug处理
-define(var_other_cystal_lev_limit, 3107).        %% 原力水晶最大等级
-define(var_other_cystal_break_flag, 3108).        %% 原力水晶是否已突破
-define(var_other_planes_repair, 3109).              %% 手动重置改版位面数据 2020.3.11
-define(var_other_cystal_lev_log, 3110).              %% 水晶等级日志
-define(var_other_cystal_cell_log, 3111).              %% 水晶开槽日志
-define(var_other_upstar_count, 3112).              %% 英雄升星次数
-define(var_other_arena_win_count, 3113).              %% 竞技场胜利次数
-define(var_other_tower_loss_count, 3114).              %% 试练塔失败次数
-define(var_other_artifact_ref_count, 3115).              %% 重铸符文次数
-define(var_other_arena_elite_war_order_reissue, 3116).        %% 2020/3/26更新之前激活段位赛战令的玩家补发
-define(var_other_planes_war_order_reissue, 3117).        %% 2020/3/26更新之前激活位面战令的玩家补发
-define(var_other_holiday_arena_team_log_id, 3118).        %% 保存上次离线时的最新日志id
-define(var_other_checkin_4_4, 3119).                         %% 签到补尝处理
-define(var_other_2020_4_4_flag, 3120).          %% 2020-4-4停服补偿七日目标是否已执行
-define(var_other_2020_4_4_holiday_arena_team_flag, 3121).          %% 2020-4-4停服补偿活动组队竞技场是否已执行
-define(var_other_is_first_return_guild_break_skill, 3122).  %% 是否首次重置联盟pvp技能

%% time_out变量(4001 - 4999)
-define(var_time_out_guild_dun_box_award, 4001).        %% 联盟副本宝箱领取数据周一5点重置
-define(var_time_out_questionnaire, 4002).        %% 问卷调查在结束时清除
-define(var_time_out_partner_reborn_cd, 4003).    %% 英雄重生cd时间

%% 角色全局变量
-define(var_role_var_worship, 1).       %% 被膜拜次数
-define(var_role_var_arena_champion_best_rank, 2).  %% 竞技冠军赛最佳名次
-define(var_role_var_arena_def_lose, 3).        %% 竞技防守失败
-define(var_role_var_worship_guild_dun, 4).        %% 联盟副本被膜拜次数
-define(var_role_var_worship_sky_ladder, 5).       %% 跨服天梯膜拜次数
-define(var_role_var_guild_dun_mail, 6).           %% 联盟副本已领取邮件[boss_id]
-define(var_role_var_sky_ladder_def_lose, 7).           %% 天梯赛防守失败
-define(var_role_var_worship_arena_cluster, 8).       %% 跨服竞技场膜拜次数
-define(var_role_var_arena_cluster_def_lose, 9).           %% 跨服竞技场防守失败
-define(var_role_var_room_fanse, 10).                   %% 个人空间粉丝关注数量
-define(var_role_var_worship_home, 11).       %% 家园点赞次数
-define(var_role_var_home_visit, 12).           %% 家园访客记录
-define(var_role_var_adventure_mine_def, 13).   %% 矿战红点
-define(var_role_var_arena_cluster_champion_best_rank, 14).  %% 跨服冠军赛最佳名次
-define(var_role_var_cluster_champion_worship, 15).  %% 跨服冠军赛被膜拜次数
-define(var_role_var_monopoly_dungeons, 16).  %% 圣夜奇境boss奖励信息
-define(var_role_var_worship_monopoly_dungeons, 17).       %% 圣夜奇境boss被点赞次数
-define(var_role_var_peak_champion_worship, 18).  %% 巅峰冠军赛被膜拜次数
-define(var_role_var_first_resonate_flag, 19).          %% 是否首次开启共鸣石碑
-define(var_role_dungeon_heaven_flag, 20).          %% 是否首次开启神装副本
-define(var_role_ban_reason, 21).       %% 禁言原因
-define(var_role_var_arena_peak_champion_best_rank, 22).  %% 巅峰冠军赛最佳名次
-define(var_role_var_holiday_arena_team_best_score, 23).  %% 活动组队竞技场最高分数

%% 角色全局天变量ssss
-define(var_role_day_var_guild_dun_rank_mail, 1).           %% 联盟副本排行奖励天次数
-define(var_role_day_var_holiday_arena_team_count, 2).      %% 活动组队竞技场每日已挑战次数

%% 时间变量
-define(var_date_week_day, week_day).           %% 周几
-define(var_date_date, date).                   %% 日期
-define(var_date_zero, zero).                   %% 今天0点时间
-define(var_date_week_number, week_number).     %% 今天0点时间
-define(var_date_five, five).                   %% 下一个5点时间
-define(var_date_month_start, month_start).     %% 本月开始时间
-define(var_date_next_month_start, next_month_start).     %% 下月开始时间

-record(m_var, {
        ver = -1
        %% 上次清空重置时间
        ,last_reset_time = 0        :: non_neg_integer()
        %% 上次清空重置日期{Year, Month, Day}
        ,last_reset_day = {0, 0, 0} :: {non_neg_integer(), non_neg_integer(), non_neg_integer()}
        %% 上次清空5点变量重置日期
        ,last_reset_five = 0        :: non_neg_integer()
        %% 上次清空周变量重置日期
        ,last_reset_week = {0, 0}   :: {non_neg_integer(), non_neg_integer()}
        %% 最后一次计算在线时间
        ,last_acc_time = 0  :: non_neg_integer()
        %% 当天在线时间
        ,acc_time = 0       :: non_neg_integer()

        %% 此次登录充值次数
        ,login_charge_count = 0       :: non_neg_integer()
        %% 累计充值次数
        ,acc_charge_count = 0       :: non_neg_integer()
        %% 此次登录充值额度
        ,login_charge_num = 0       :: non_neg_integer()

        %% 今天累计登录次数
        ,day_login = 0      :: non_neg_integer()
        %% 累计登录次数
        ,acc_login_count = 0      :: non_neg_integer()
        %% 累计在线时间(从开始到现在，不会清0)
        ,total_acc_time = 0 :: non_neg_integer()
        %% 累计登录天数
        ,acc_days = 1       :: non_neg_integer()
        %% 最大连续登录天数
        ,best_days = 1      :: non_neg_integer()
        %% 当前连续登录天数
        ,now_days = 1       :: non_neg_integer()
        %% 月累计登录天数
        ,month_days = 1     :: non_neg_integer()
        %% 天变量储存 {Type, Val} 每天0点清空
        ,day_vars = []      :: [tuple()]
        %% 每天0晨5点清变量
        ,five_vars = []     :: [tuple()]
        %% 周变量储存 {Type, Val} 周日晚0点清空
        ,week_vars = []     :: [tuple()]
        %% 月变量储存 {Type, Val} 每月1号0点清空
        ,month_vars = []    :: [tuple()]
        %% 自动超时变量
        ,timeout_vars = []  :: [tuple()]
        %% 累计变量储存
        ,acc_vars = []      :: [tuple()]
        %% 特殊变量
        ,other_vars = []    :: [tuple()]
        %% 周5点变量储存 {Type, Val} 周日晚5点清空
        ,week_five_vars = [] :: [tuple()]
        %% 周5点变量重置时间
        ,week_five_time = 0  :: non_neg_integer()
    }
).

%% 角色变量 支持离线操作 多人操作
-record(role_var, {
        id = {0, "", 0}       :: tuple()
        %% 变量
        ,vars = []            :: [tuple()]
    }
).
