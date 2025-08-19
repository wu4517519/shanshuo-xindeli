%%----------------------------------------------------
%% 触发器相关数据结构
%% 用于需要动态增减触发器的情况，对于固定的调用请写入代码中
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------

%% 触发器类型
-define(trigger_type_normal, 0).  %% 规则

%% 触发器定义
-record(trigger, {
        id = 1          :: pos_integer()
        %% 标签
        ,label          :: atom()
        %% 回调模块
        ,m              :: undefined | atom()
        %% 回调函数
        ,f              :: function() | atom()
        %% 类型
        ,type = 0       :: non_neg_integer()
        %% 参数函数，在回调时系统会自动在前面添加Evt和Role参数
        ,a = []         :: list()
    }
).

%% ----------------------------------------------------
%% 角色事件
%% ----------------------------------------------------

%% 创角
-record(evt_create, {}).

%% 起名
-record(evt_name, {}).

%% 月卡激活
-record(evt_month_card, {
    %% 月卡类型
    type = 0
}).

%% 投资计划激活
-record(evt_charge_invest, {
}).

%% 成长基金激活
-record(evt_charge_fund, {
}).

%% 充值
-record(evt_pay, {
    %% 获得钻石
    gold = 0
    %% 附加数据
    ,info = #{}
}).

%% 高级召唤豪礼
-record(evt_high_recruit, {
    %% 召唤次数
    count = 0
    %% 附加数据
    ,info = #{}
}).

%% 先知召唤豪礼
-record(evt_recruit_high_gift, {
    %% 召唤次数
    count = 0
    %% 附加数据
    ,info = #{}
}).

%% 累计充值
-record(evt_pay_acc, {
    %% 获得钻石
    gold = 0
}).

%% 累计充值
-record(evt_charge_acc, {
    %% 充值钻石
    gold = 0
}).

%% 点金
-record(evt_convert, {
}).

%% 角色升级事件
-record(evt_levup, {
    %% 原等级
    old_lev = 0         :: non_neg_integer()
    %% 当前等级
    ,lev = 0            :: non_neg_integer()
}).

%% 地图单位点击
-record(evt_unit_click, {
    %% 单位ID
    id = 0          :: non_neg_integer()
    %% 类型
    ,type = 0        :: non_neg_integer()
    %% 基础ID
    ,base_id = 0    :: non_neg_integer()
    %% 操作类型
    ,do_type = -1   :: integer()
}).

%% 获得物品事件
-record(evt_get_item, {
    %% 物品基础ID
    base_id = 1     :: pos_integer()
    %% 获得数量
    ,num = 1        :: pos_integer()
}).

%% 删除物品
-record(evt_del_item, {
    %% 物品基础ID
    base_id         :: pos_integer()
    %% 物品数量
    ,num = 0        :: pos_integer()
}).

%% 使用物品
-record(evt_use_item, {
    %% 物品基础ID
    base_id         :: pos_integer()
    %% 物品数量
    ,num = 0        :: pos_integer()
}).

%% 使用指定类型物品
-record(evt_use_item_type, {
    %% 物品类型
    type = 0        :: non_neg_integer()
}).

%% 接受任务
-record(evt_accept_quest, {
    %% 任务ID
    id = 0          :: pos_integer()
}).

%% 提交任务
-record(evt_commit_quest, {
    %% 任务ID
    id = 0          :: pos_integer()
    %% 任务类型
    ,type = 0
}).

%% 任务完成条件
-record(evt_finish_quest, {
    %% 任务ID
    id = 0          :: pos_integer()
}).

%% 放弃任务
-record(evt_giveup_quest, {
    %% 任务ID
    id = 0          :: pos_integer()
}).

%% 战斗胜利
-record(evt_combat_win, {type = 0}).

%% 战斗失败
-record(evt_combat_lose, {type = 0}).

%% 击杀npc事件 胜利
-record(evt_kill_npc, {
    %% 单位ID
    id = 0          :: non_neg_integer()
    %% 战斗怪基础ID
    ,base_id = 1    :: pos_integer()
    %% 宿主怪基础ID
    ,host_base_id = 1    :: pos_integer()
    %% 击杀的数量
    ,num = 1        :: pos_integer()
}).

%% 击杀npc事件 失败
-record(evt_kill_npc_lose, {
    %% 单位ID
    id = 0          :: non_neg_integer()
    %% 基础ID
    ,base_id = 1     :: pos_integer()
    %% 宿主怪基础ID
    ,host_base_id = 1    :: pos_integer()
    %% 击杀的数量
    ,num = 1        :: pos_integer()
}).

%% 与单位战斗事件
-record(evt_fight_unit, {
    %% 单位ID
    id = 0          :: non_neg_integer()
    %% 基础ID
    ,base_id = 1     :: pos_integer()
    %% 宿主怪基础ID
    ,host_base_id = 1    :: pos_integer()
    %% 击杀的数量
    ,num = 1        :: pos_integer()
}).

%% 获得铜钱事件
-record(evt_gain_coin, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去金币事件
-record(evt_loss_coin, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 获得银币事件
-record(evt_gain_silver_coin, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去英雄经验
-record(evt_loss_hero_exp, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去银币事件
-record(evt_loss_silver_coin, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 获得蓝钻事件
-record(evt_gain_gold, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去蓝钻事件
-record(evt_loss_gold, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 获得红钻事件
-record(evt_gain_red_gold, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去红钻事件
-record(evt_loss_red_gold, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 失去红蓝钻事件
-record(evt_loss_red_gold_or_gold, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 扣除体力事件
-record(evt_gain_energy, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 扣除体力事件
-record(evt_loss_energy, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 消耗神格
-record(evt_loss_hero_soul, {
    %% 数量
    val = 1         :: pos_integer()
}).

%% 获得活跃度
-record(evt_gain_activity, {
    %% 值
    val = 0
}).

%% 获得联盟贡献
-record(evt_gain_guild, {
    %% 值
    val = 0
}).

%% 消耗联盟贡献
-record(evt_loss_guild, {
    %% 值
    val = 0
}).

%% 消耗资产
-record(evt_loss_assets, {
    %%　资产Id
    id = 0
    %% 值
    ,val = 0
}).

%% 0点更新
-record(evt_zero_push, {
}).

%% 登录客户端数据加载完成
-record(evt_cli_loaded, {
    %% 登录方式 0:正常 1:登录器登录 2:大厅登陆
    mod = 0             :: non_neg_integer()
}).

%% 进入地图事件
-record(evt_enter_map, {
    %% 地图id
    id = 1          :: pos_integer()
    %% 地图基础id
    ,base_id = 1    :: pos_integer()
    %% 进入点x坐标
    ,x = 0          :: non_neg_integer()
    %% 进入点y坐标
    ,y = 0          :: non_neg_integer()
}).

%% 离开地图事件
-record(evt_leave_map, {
    %% 地图id
    id = 1          :: pos_integer()
    %% 地图基础id
    ,base_id = 1    :: pos_integer()
    %% 离开时所在x坐标
    ,x = 0          :: non_neg_integer()
    %% 进入时所在y坐标
    ,y = 0          :: non_neg_integer()
}).

%% 角色移动事件
-record(evt_move_map, {
    % 地图baseId
    base_id = 1     :: non_neg_integer()
    % X目标
    ,x = 0           :: non_neg_integer()
    %% Y目标
    ,y = 0          :: non_neg_integer()
}).

%% 剧情播放完成
-record(evt_broadcast_drama, {
    %% 剧情BaseId
    base_id = 0
}).

%% 播放引导完成
-record(evt_finish_guide, {
    %% 剧情BaseId
    base_id = 0
}).

%% 神装副本第一次开启
-record(holy_eqm_frist_open, {
}).

%% 进入副本事件
-record(evt_dungeon_enter, {
    %% 副本类型（dungeon.hrl中定义）
    type = 0
    %% 次数
    , count = 0
    %% 副本信息
    , info = #{}
}).

%% 副本通关事件
-record(evt_dungeon_pass, {
    %% 副本类型（dungeon.hrl中定义）
    type = 0
    %% 副本基础Id
    , dungeon_id = 0
    %% 副本通关信息
    , info = #{}
}).

%% 副本制作完成
-record(evt_dungeon_make, {
    %% 副本ID
    dun_id = 0
}).

%% 扫荡
-record(evt_dungeon_auto, {
    %% 次数
    count = 0
}).

%% 副本快速战斗
-record(evt_dungeon_fast_combat, {}).

%% 冒险进入房间
-record(evt_enter_adventure, {
     floor = 0
     ,room_id = 0
     ,evt_id = 0
}).

%% 星命塔通关事件
-record(evt_star_tower_pass, {
    %% 层数
    tower = 0
}).

%% 好友
-record(evt_friend, {
    %% 好友数量
    num = 0
}).

%% 跨服好友
-record(evt_friend_cluster, {
    %% 好友数量
    num = 0
}).

%% 好友聊天
-record(evt_friend_sns, {}).

%% 获得伙伴
-record(evt_gain_partner, {
    %% 伙伴
    partners = []
}).

%% 向好友赠送
-record(evt_friend_present, {
    %% 赠送道具/资产Id
    base_id = 0
    %% 赠送值
    , val = 0
}).

%% 发起战斗
-record(evt_combat_start, {
    %% 发起者好友Id
    fid
    %% 战斗类型
    , type
    %% 附加数据
    , ext = #{}
}).

%% 战斗剧情
-record(evt_combat_drama, {
    %% 战斗类型
    type = 0
    %% 战斗阶段
    ,step
    %% 回合数
    ,round = 0
    %% 单位信息
    ,base_ids = []
    %% 附加参数
    ,ext = []
}).

%% 加入联盟
-record(evt_guild_join, {}).

%% 联盟捐献
-record(evt_guild_donate, {
    %% 捐献类型
    type = 0
}).

%% 联盟捐献总计消耗X资产
-record(evt_guild_donate_expend, {
    %% 捐献类型
    type = 0
    ,loss = []
}).

%% 战力变化
-record(evt_power, {
    %% 战斗类型
    combat_type = 0
}).

%% 投资计划
-record(evt_invest, {
    %% 投资类型
    type = 0
}).

%% 参与活动
-record(evt_holiday, {
    %% 活动Id
    camp_id = 0
    %% 活动基础Id
    , bid = 0
}).

%% 伙伴升星
-record(evt_partner_star, {star = 0}).

%% 伙伴融合升星
-record(evt_partner_star_up, {bid = 0, star = 0}).

%% 伙伴融合升星特殊触发
-record(evt_partner_star_up_specific, {bid = 0, star = 0}).

%% 获得指定id、星级的伙伴
-record(evt_add_new_partner_bi_bid, {bid = 0, star = 0}).

%% 伙伴变化事件
-record(evt_partner, {
    %% 附加信息
    ext = #{}
}).

%% 英雄升级
-record(evt_partner_levelup, {bid = 0, lev = 0}).

%% 英雄装备精炼
-record(evt_partner_enchant_eqm, {
    %% 次数
    count
}).

%% 英雄装备变化
-record(evt_partner_eqm, {}).

%% 英雄装备神器
-record(evt_partner_artifact, {}).

%% 分解英雄
-record(evt_partner_decompose, {count = 0, star = 0}).

%% 参与联盟副本
-record(evt_guild_dun_fight, {
    %% 扫荡次数
    count
    %% BossId
    , boss_id
}).

%% 联盟副本Boss最后一击
-record(evt_guild_dun_fight_ko, {
    %% BossId
    boss_id
}).

%% 公会副本中，单场战斗累计造成X伤害
-record(evt_guild_dun_damage, {
    %% BossId
    dps = 0
}).

%% 连续签到天数
-record(evt_checkin, {
    %% 当前签到时间
    now = 0
}).

%% 竞技场挑战
-record(evt_arena_fight, {}).

%% 竞技场挑战结果
-record(evt_arena_fight_result, {
    %% 战斗结果
    result
    ,use_sprite = 0
}).

%% 竞技场排名
-record(evt_arena_rank, {
    %% 新排名
    rank
}).

%% 竞技场段位
-record(evt_arena_score_lev, {
    %% 新段位
    score_lev
}).

%% 竞技场积分
-record(evt_arena_score, {
    %% 新积分
    score
}).

%% 竞技场积分
-record(evt_arena_score2, {
    %% 新积分
    score
}).

%% 竞技场使用指定英雄
-record(evt_arena_use_partner, {
    bids = []
    ,result = 0
}).

%% 召唤
-record(evt_recruit, {
    group = 0
    %% 召唤次数
    ,count = 0
    %% 召唤英雄信息
    ,partner_infos = []
}).

%% 先知殿召唤
-record(evt_recruit_high, {
    group = 0
    %% 召唤次数
    ,count = 0
}).

%% 8日目标领取第x日奖励
-record(evt_login_days_reward, {
    day = 0
}).

%% 装备熔炼
-record(evt_eqm_sell, {}).

%% 第一次上架
-record(evt_market_silver_first_on_sale, {}).

%% 金币市场购买
-record(evt_market_gold_buy, {
     %% 资产
     assets
     %% 价格
     , price
     %% 道具数量
     , num
}).

%% 金币仙市出售获得金币
-record(evt_market_coin_sold, {
    %% 道具基础ID
    base_id = 0
    %% 价格
    , price = 0
    %% 数量
    , num
}).

%% 银币仙市出售物品
-record(evt_market_silver_sold, {
    %% 收益{资产类型(coin|gold), 资产值}
    assets = []
    %% 出售的道具#market_silver_draw_item{}
    , sold_items = []
}).

%% 银币仙市购买物品
-record(evt_market_silver_buy, {
    %% 价格
    price
    %% 数量
    , num = 0
}).

%% 聊天事件
-record(evt_say, {
    %% 频道
    channel
}).

%% 冒险探索房间
-record(evt_adventure_explore, {
    %% 数量
    num = 0
}).

%% 通关星命塔
-record(evt_star_tower_floor_pass, {
}).

%% 冒险掠夺
-record(evt_adventure_plunder, {
    %% 掠夺状态
    status
}).

%% 冒险掠夺结果
-record(evt_adventure_plunder_result, {
    %% 掠夺状态
    result
}).

%% 进入神界冒险X层
-record(evt_adventure_goto_floor, {
    %% 层ID
    id
}).

%% 冒险猜拳
-record(evt_adventure_finger_guessing, {
    %% 猜拳结果
    result
}).

%% 冒险开宝箱
-record(evt_adventure_box, {
    %% 获得道具
    items = []
}).

%% 冒险房间完成通关
-record(evt_adventure_room_finish, {evt_id = 0, room_id = 0}).

%% 冒险答题全对
-record(evt_adventure_answer_all_right, {}).

%% 冒险击杀小怪
-record(evt_adventure_kill_mon, {}).

%% 冒险使用英雄击杀怪物
-record(evt_adventure_use_partner, {bids = []}).

%% 挑战个人BOSS
-record(evt_boss_fight, {}).

%% 挑战个人BOSS结果
-record(evt_boss_fight_result, {
    %% 结果
    result
    %% BossId
    , boss_id
}).

%% 挑战世界BOSS
-record(evt_world_boss_fight, {}).

%% 击杀世界BOSS的最后一击
-record(evt_world_boss_fight_ko, {}).

%% 星命占卜
-record(evt_star_divination, {
    %% 类型
    type
    %% 次数
    , count
}).

%% 星命命格变化
-record(evt_star_natal, {}).

%% 星命升级
-record(evt_star_level_up, {}).

%% 星命命格升星
-record(evt_star_natal_level_up, {
    %% 命格
    natal
}).

%% 阵法开启
-record(evt_formation_open, {}).

%% 阵法升级
-record(evt_formation_level_up, {
    %% 升级后等级
    lev
}).

%% 发放联盟成员红包
-record(evt_guild_mem_red_packet_send, {
    %% 红包类型
    type = 0
}).

%% 发放联盟成员红包总计价值X钻石
-record(evt_guild_mem_red_packet_price, {
    %% 红包类型
    type = 0
    ,max_val = 0
    ,assets = 0
}).

%% 领取联盟红包
-record(evt_guild_red_packet_reward, {
    %% 红包类型
    type = 0
}).

%% 获得X次公会红包的手气最佳
-record(evt_guild_redpacket_best, {}).

%% 挑战无尽试炼
-record(evt_endless_fight, {}).

%% 通过老版无尽试炼
-record(evt_endless_pass, {
    %% 关卡数
    round = 0
}).

% 通过新版水无尽试炼
-record(evt_endless_pass_water, {
    %% 关卡数
    round = 0
}).

% 通过新版火无尽试炼
-record(evt_endless_pass_fire, {
    %% 关卡数
    round = 0
}).

% 通过新版风无尽试炼
-record(evt_endless_pass_wind, {
    %% 关卡数
    round = 0
}).

% 通过新版光暗无尽试炼
-record(evt_endless_pass_light_dark, {
    %% 关卡数
    round = 0
}).

%% 无尽试炼派出
-record(evt_endless_appoint, {}).

%% 参与女神试炼
-record(evt_valentine_boss, {}).

%% 挑战材料副本
-record(evt_dungeon_stone_fight,{
    %% 材料副本类型
    type = 0
}).

%% 参与联盟远航
-record(evt_shipping,{quality=0}).

%% 远航刷新
-record(evt_shipping_refresh,{}).

%% 参与帮会战
-record(evt_guild_war_join,{}).

%% 帮会战获得名次
-record(evt_guild_war_top,{rank = 0}).

%% 帮会战获得名次
-record(evt_guild_war_join_and_win,{}).

%% 萌兽夺宝雇佣
-record(evt_escort_enter,{}).

%% 参与萌兽寻宝掠夺
-record(evt_escort_fight,{}).

%% 圣器激活
-record(evt_hallows_activate, {id = 0}).

%% 圣器总阶数
-record(evt_hallows_all_step, {}).

%% 圣器等级
-record(evt_hallows_step, {}).

%% 上阵英雄宝石总等级
-record(evt_stone_all_lv, {}).

%% 单英雄宝石要求
-record(evt_partner_stone_all_lv, {}).

%% 联盟技能
-record(evt_guild_skill, {}).

%% 兑换购买
-record(evt_exchange, {type = 0}).

%% 帮会副本加buff
-record(evt_guild_dun_buff, {}).

%% 抽奖次数
-record(evt_dial, {count = 0}).

%% 圣器精华
-record(evt_loss_hallows_essence, {count = 0}).

%% 当前挂机秒数
-record(evt_hook_time, {}).

%% 帮会活动任务等级
-record(evt_guild_quest_lev, {lev = 0}).

%% 帮会战
-record(evt_guild_war, {}).

%% 神秘商店购买
-record(evt_mystery_buy, {
    type = 0
}).

%% 橙装进阶
-record(evt_eqm_compound, {}).

%% 远征通关
-record(evt_expedition_fight, {round = 0, difficulty = 0, count = 1, is_rank = 1}).

%% 远征打开宝箱
-record(evt_expedition_open_box, {}).

%% 星河神殿
-record(evt_primus_fight, {}).

%% 符文合成
-record(evt_artifact_compose, {}).

%% 击败冒险BOSS X次
-record(evt_adventure_boss_fight_count, {}).

%% 英雄进阶 X次
-record(evt_partner_advance, {}).

%% 开启X个冒险宝箱
-record(evt_adventure_treasure_open, {}).

%% 冒险商店购买X次
-record(evt_adventure_trade_count, {}).

%% 装备锻造20次
-record(evt_equipment_compound, {count = 0}).

%% 获得X个Y星英雄
-record(evt_partner_add_new, {star = 0}).

%% 冒险使用道具X次
-record(evt_adventure_item_expend_count, {id = 0}).

%% 神器强化X次
-record(evt_hallows_step_intensify, {}).

%% 符文重铸X次
-record(evt_artifact_recast, {}).

%% 符文重铸出指定技能X次
-record(evt_artifact_recast_skills, {skills = []}).

%% 合成X品质符文Y次
-record(evt_artifact_compose_quality, {id = 0}).

%% 远征通关(无初始)
-record(evt_expedition_fight_count, {id = 0, count = 1}).

%% 制作元宵X个
-record(evt_holiday_make_dumplings, {count = 0}).

%% 完成X层冒险
-record(evt_adventure_floor_count, {}).

%% 参加X次跨服天梯
-record(evt_cross_server_ladder, {}).

%% 参加X次冠军赛押注
-record(evt_championships_bet, {}).

%% 在冠军赛押注中压中X次
-record(evt_championships_bet_win, {}).

%% 在冠军赛押注中连续压中X次
-record(evt_championships_bet_cont_win, {count = 0}).
%% 在同一季冠军赛押注中连续压中X次
-record(evt_championships_bet_cont_win_day, {count = 0}).

%% 在同一季周冠军赛押注中连续压中X次
-record(evt_cluster_championships_bet_cont_win_day, {count = 0}).

%% 巅峰冠军赛同一赛季竞猜成功X次
-record(evt_peak_championships_bet_cont_win_season, {count = 0}).

%% 巅峰冠军赛结算时进入X名Y次
-record(evt_peak_championships_end_rank, {rank = 0}).

%% 参与一次巅峰冠军赛
-record(evt_peak_championships_takepartin, {}).

%% 参与一次跨服冠军赛
-record(evt_cluster_championships_takepartin, {}).

%% 在冠军赛进入32强
-record(evt_championships_32, {}).

%% 在冠军赛结算时进入X名Y次
-record(evt_championships_end_rank, {rank = 0}).

%% 在周冠军赛结算时进入X名Y次
-record(evt_cluster_championships_end_rank, {rank = 0}).

%% 跨服天梯进入过前X名
-record(evt_sky_ladder_rank, {rank = 0}).

%% 跨服天梯结算时进入前X名
-record(evt_sky_ladder_end_rank, {rank = 0}).

%% 跨服天梯累计挑战胜利X次
-record(evt_sky_ladder_win, {}).

%% 精英赛达到段位
-record(evt_arena_elite_rank, {rank = 0}).

%% 精英赛连胜X次
-record(evt_arena_elite_cont_win, {count = 0}).

%% 精英赛累计胜利X次
-record(evt_arena_elite_win_count, {}).

%% 精英赛王者赛参与X次
-record(evt_arena_elite_champion, {combat_type = 0}).

%% 精英赛结算时段位达到X
-record(evt_arena_elite_end_lev, {lev = 0, score = 0}).

%% 精英赛结算时排名达到X
-record(evt_arena_elite_end_rank, {rank = 0}).

%% 砸蛋次数
-record(evt_holiday_break_egg, {count = 0}).

%% 参与活动BOSS
-record(evt_fight_holiday_boss, {}).

%% 通关指定活动BOSS关卡
-record(evt_pass_holiday_boss, {id = 0}).

%% 活动BOSS获得积分
-record(evt_holiday_boss_get_score, {}).

%% 参与试炼之境活动BOSS
-record(evt_fight_holiday_boss_new, {}).

%% 通关试炼之境指定活动BOSS关卡
-record(evt_pass_holiday_boss_new, {id = 0, difficulty = 0}).

%% 新英雄预览
-record(evt_recruit_trial_partner, {bid = 0}).

%% 录像管点赞
-record(evt_replay_hall_like, {}).

%% 录像分享
-record(evt_replay_share, {}).

%% 成长之路分享
-record(evt_grow_share, {}).

%% 荣誉墙分享
-record(evt_honor_share, {}).

%% 观看录像
-record(evt_replay_hall_watch, {}).

%% 元素神殿通关
-record(evt_element_temple_pass, {round = 0}).

%% 元素神殿排行榜结算时累计获得X次前Y名
-record(evt_element_temple_end_rank, {rank = 0}).

%% pvp战斗结算后
-record(evt_combat_pvp_over, {round = 0, atk_power, def_power, halo_dizzy_num = 0, result, hp_info, max_num_diff, kill_info, dizzy_info}).

%% 战斗结算后
-record(evt_combat_over, {hurt_statistics_a = [], curt_statistics_a = [], combat_type = 0, continue_hurt = [],
    anti_kill_num = 0, halo_kill_num = 0, revive_info = [], dodge_count = 0, max_fire_num = 0, sprite_kill_num = 0}).

%% 完美通关天界副本前X章
-record(evt_dun_heaven_perfectpass, {chapter_id = 0}).

%% 跨服竞技场累计获胜X场
-record(evt_arena_cluster_win, {}).

%% 跨服竞技场结算时排名前X
-record(evt_arena_cluster_end_rank, {rank = 0}).

%% 战斗中累计触发X次天平模式
-record(evt_combat_balance, {}).

%% 学习天赋技能技能
-record(evt_partnerskill_learn, {lev = 0}).

%% 首次进入家园
-record(evt_first_enter_home, {}).

%% 进入家园
-record(evt_enter_home, {}).

%% 拜访他人家园
-record(evt_visit_home, {}).

%% 点赞别人
-record(evt_worship, {type = 0}).

%% 收取家园币
-record(evt_gain_home_coin, {}).

%% 为自己家园起名一次
-record(evt_rename_home, {}).

%% 舒适度达到
-record(evt_home_soft, {soft = 0}).

%% 给萌宠准备食物
-record(evt_home_pet_set_items, {}).

%% 进入矿战
-record(evt_enter_adventure_mine, {}).

%% 部署矿战防守阵容
-record(evt_mine_save_defense, {}).

%% 购买矿工
-record(evt_mine_buy_miner, {}).

%% 掠夺他人矿脉
-record(evt_mine_combat, {}).

%% 占领矿脉
-record(evt_mine_owned, {}).

%% 神器精炼
-record(evt_hallows_refine, {lev = 0}).

%% 周冠军赛发弹幕
-record(evt_cluster_champion_sub_count, {}).

%% 周冠军赛参与
-record(evt_cluster_champion_join, {}).

%% 萌宠收藏中不同的珍品数达到X个
-record(evt_get_speciality, {}).

%% 萌宠旅行时长累计达到X小时
-record(evt_travel_time, {time = 0}).

%% 萌宠旅行累计带回红色家具n件
-record(evt_get_furniture, {num = 0}).

%% 魔液炼金
-record(evt_extract_start, {}).

%% 收取魔液
-record(evt_extract_award, {}).

%% 石碑升级
-record(evt_resonate_levup, {}).

%% 学院试炼关卡
-record(evt_term_beigns_order, {
    count = 0
}).

%% 学院试炼通关难度
-record(evt_term_beigns_win_order, {
    difficulty = 0
    }).

%% 学院试炼提交试卷
-record(evt_term_beigns_paper, {
    count = 0
}).

%% 学院试炼Boss
-record(evt_term_beigns_boss, {
    count = 0
}).

%% 新增N个好友
-record(evt_add_friend, {
    count = 0
}).

%% 精灵商店购买N次
-record(evt_mystery_mall_buy, {
    count = 0
}).

%% 神装祈祷N次
-record(evt_holy_eqm_lottery, {
    count = 0
}).

%% 神装洗练N次
-record(evt_holy_eqm_ref, {
    count = 0
}).

%% 超凡段位赛挑战N次
-record(evt_arena_elite_combat_count, {
    count = 0
}).

%% 天界副本战斗胜利或扫荡N次
-record(evt_dun_heaven_win, {
    count = 0
}).

%% 元素圣殿战斗胜利或扫荡N次
-record(evt_element_temple_win, {
    count = 0
}).

%% 完成英雄副本N次
-record(evt_partner_dungeon_stone_win, {
    count = 0
}).

%% 先知英雄转换N次
-record(evt_recruit_convert, {
    count = 0
}).

%% 领取N次挂机奖励
-record(evt_get_hook_count, {
    count = 0
}).

%% 周冠军赛竞猜N次
-record(evt_arena_cluster_champion_bet, {
    count = 0
}).

%% 获得N个友情点
-record(evt_get_friend_point, {
    count = 0
}).

%% 获得N个钻石
-record(evt_get_gold, {
    count = 0
}).

%% 使用流星弹道具N次
-record(evt_petard_meteor, {
    count = 0
}).

%% 使用礼花炮道具N次
-record(evt_petard_firework, {
    count = 0
}).

%% 抢到N个其他玩家发的红包
-record(evt_petard_red_packet, {
    count = 0
}).

%% 发送N个红包
-record(evt_petard_send_red_packet, {
    count = 0
}).

%% 贡献N点全服花火热度（即计算个人花火积分即可）
-record(evt_petard_score, {
    count = 0
}).

%% 燃放N次烟花（包括大小）
-record(evt_use_petard, {
    count = 0
}).

%% 捐献N点甜蜜贡献
-record(evt_donate_sweet_score, {
    count = 0
}).

%% 进行N次普通召唤
-record(evt_normal_recruit, {
    count = 0
}).

%% 进行N次精英召唤
-record(evt_elite_recruit, {
    count = 0
}).

%% 精英召唤 召唤出X个Y星英雄
-record(evt_elite_recruit_info, {
    partner_infos = []
}).

%% 进行N次精灵抽奖
-record(evt_sprite_lottery, {
    count = 0
}).

%% 进行N次活动召唤
-record(evt_recruit_lottery, {
    count = 0
}).

%% 获得指定精灵
-record(evt_appoint_sprite, {
    bids = []
}).

%% 将指定精灵合成到N星(获得指定N星精灵)
-record(evt_appoint_sprite_compound, {
    bids = []
}).

%% 使用指定精灵参与竞技场N次
-record(evt_arena_use_sprite, {
    bids = []
    ,result = 0
}).

%% 组队竞技场队伍累计胜利N次
-record(evt_arena_team_win, {
    count = 0
}).

%% 作为队长参与组队竞技场挑战N次
-record(evt_arena_team_leader_join, {
    count = 0
}).

%% 组队竞技场仅用己方前两位出站的选手就击败了对方全部选手累计N次
-record(evt_arena_team_two_win, {
    count = 0
}).

%% 累计获得组队竞技场赛季结算前5名N次
-record(evt_arena_team_season_five, {
    count = 0
}).

%% 获得组队竞技场赛季结算第1名N次
-record(evt_arena_team_season_one, {
    count = 0
}).

%% 作为队伍首个出战的选手击败对方全部三位选手累计N次
-record(evt_arena_team_first, {
    count = 0
}).

%% 作为队伍最后出战的选手击败对方全部三位选手累计N次
-record(evt_arena_team_last, {
    count = 0
}).

%% 组队竞技场创建队伍N次
-record(evt_arena_team_season_found_team, {
    count = 0
}).

%% 参与组队竞技场挑战N次
-record(evt_arena_team_join, {
    count = 0
}).

%% 被对手挑战并防守成功N次
-record(evt_arena_team_defense_success, {
    count = 0
}).

%% 一场比赛里杀两队
-record(evt_arena_team_double_kill, {
}).

%% 挑战公会秘境N次
-record(evt_guild_secret_area_combat, {
    count = 0
}).

%% 进行一次精灵融合
-record(evt_sprite_compound, {
}).

%% 孵化X个蛋蛋
-record(evt_sprite_hatch, {
}).

%% 加速1个蛋蛋
-record(evt_sprite_hatch_expedite, {
}).

%% 上阵1个精灵
-record(evt_sprite_set_pos, {
}).

%% 古树复苏等级达到X级
-record(evt_sprite_tree, {
}).

%% 进入圣夜奇境开始神秘之旅
-record(evt_enter_monopoly,{}).

%% 大富翁某地图达到X探索度
-record(evt_monopoly_develop,{
    stage_id = 0
    ,develop = 0
}).

%% 使用大富翁骰子
-record(evt_monopoly_dice,{
    type = 0
}).

%% 参与奇境BOSS
-record(evt_monopoly_dungeon, {
}).

%% 杀了奇境BOSS
-record(evt_monopoly_kill_boss, {}).


%% 进入位面探险
-record(evt_enter_secret_dun, {}).

%% 位面探险击杀守卫
-record(evt_enter_secret_kill_monster, {}).

%% 位面探险击杀守卫(七日目标/战令修复处理时使用)
-record(evt_enter_secret_kill_monster2, {count = 1}).

%% 遇到一个复活神坛
-record(evt_enter_secret_reply, {}).

%% 成功雇佣一个英雄
-record(evt_enter_secret_loan, {}).

%% 获取探险宝箱
-record(evt_enter_secret_treasure, {}).

%% 位面探险通关
-record(evt_enter_secret_pass, {dun_id = 0}).

%% 位面改版通关
-record(evt_planes_pass, {}).

%% 位面改版击杀守卫和怪物
-record(evt_planes_kill_guard, {}).

%% 参与年兽活动
-record(evt_enter_nian, {}).

%% 挑战小年兽
-record(evt_nian_fight_monster, {}).

%% 挑战大年兽
-record(evt_nian_fight_big_monster, {}).

%% 获得红包
-record(evt_nian_red_packet, {}).

%% 放烟花
-record(evt_nian_firework, {}).

%% 挑战金色年兽
-record(evt_nian_fight_gold_monster, {}).

%% 获得X个永久皮肤
-record(evt_skin, {}).

%% 活动组队竞技场进入场景
-record(evt_enter_holiday_arena_team, {}).

%% 活动组队竞技场完成X次段位提升
-record(evt_holiday_arena_team_lev_up, {}).

%% 活动组队竞技场组队X次
-record(evt_holiday_arena_team_join_team, {}).

%% 活动组队竞技场挑战N次
-record(evt_holiday_arena_team_combat_count, {}).

%% 活动组队获得胜利N次
-record(evt_holiday_arena_team_combat_win_count, {}).

%% 公会技能突破
-record(evt_guild_break_skill, {}).
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%% 成长之路任务触发 %%%%%%%%%%%%%%%%%
-record(r_evt_power, {power = 0, cache = #{}}).

-record(r_evt_role_lev, {cache = #{}}).

%% 合成X星英雄
-record(r_evt_hero_compose, {cache = #{}}).

%% 召唤库获得X星英雄
-record(r_evt_first_recruit, {cache = #{}}).

%% 通关试炼塔
-record(r_evt_star_tower_floor, {cache = #{}}).

%% 通关老版无尽试炼
-record(r_evt_endless_pass, {round = 0, cache = #{}}).

%% 通关新版水无尽试炼
-record(r_evt_endless_pass_water, {round = 0, cache = #{}}).

%% 通关新版火无尽试炼
-record(r_evt_endless_pass_fire, {round = 0, cache = #{}}).

%% 通关新版风无尽试炼
-record(r_evt_endless_pass_wind, {round = 0, cache = #{}}).

%% 通关新版光暗无尽试炼
-record(r_evt_endless_pass_light_dark, {round = 0, cache = #{}}).

%% 远征通关
-record(r_evt_expedition_pass, {cache = #{}}).

%% 根据注册天数记录
-record(r_evt_role_register_days, {cache = #{}}).

%% 获取第X个X星英雄
-record(r_evt_partner_get, {cache = #{}}).

%% 首次挑战星河神殿
-record(r_evt_primus_first_fight_pass, {rank = 0, cache = #{}}).

%% 星河神殿第X名首次挑战成功
-record(r_evt_primus_first_fight_rank, {rank = 0, cache = #{}}).

%% 装备符文
-record(r_evt_partner_eqpt_item, {cache = #{}}).

%% 学习天赋技能技能
-record(r_evt_first_partnerskill_learn, {cache = #{}}).

%% 加入一个公会
-record(r_evt_join_guild, {cache = #{}}).

%% 创建一个公会
-record(r_evt_build_guild, {cache = #{}}).

%% 神器达到X级
-record(r_evt_hallows_rank, {cache = #{}}).

%% 个人空间关注
-record(r_evt_room_liked, {cache = #{}}).

%% 添加第X个好友
-record(r_evt_friend_add, {cache = #{}}).

%% 添加第X个跨服好友
-record(r_evt_friend_cluster_add, {cache = #{}}).

%% 首次获得跨服竞技场结算
-record(r_evt_arena_cluster_rankget, {cache = #{}}).

%% 跨服竞技场结算首次进入前X名
-record(r_evt_arena_cluster_rank, {cache = #{}}).

%% 冠军赛首次获得前X强
-record(r_evt_championships_end_rank, {cache = #{}}).

%% 跨服天梯结算首次进入前X名
-record(r_evt_sky_ladder_end_rank, {cache = #{}}).

%% 首次获得段位赛段位结算
-record(r_evt_arena_elite_end_levget, {cache = #{}}).

%% 段位赛首次达到X段位
-record(r_evt_arena_elite_end_lev, {cache = #{}}).

%% 段位赛每次赛季结算达到前X名
-record(r_evt_arena_elite_end_rankget, {cache = #{}}).

%% 第一次达到竞技场前X名
-record(r_evt_arena_firstrank_end, {cache = #{}}).

%% 竞技场累计被膜拜X次
-record(r_evt_arena_like_number, {cache = #{}}).

%% 公会副本首次伤害排名为前X名（结算时为准）
-record(r_evt_guild_dun_rank, {cache = #{}}).

%% 公会战首次战绩达到前X名（结算时为准）
-record(r_evt_guild_war_rank, {cache = #{}}).

%% 首次给英雄装备神装极品4件套（同一星级）
-record(r_evt_partner_holy_eqpt, {cache = #{}}).


