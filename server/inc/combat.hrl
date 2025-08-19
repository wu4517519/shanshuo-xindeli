%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 15. 十二月 2016 17:15
%%%-------------------------------------------------------------------
-ifndef(COMBAT_H_).
-define(COMBAT_H_, 1).

-include("common.hrl").
-include("attr.hrl").
-include("skill.hrl").


-define(MAX_DISTANCE, 150000).    %% 跑完一回合的长度, 需要的时间是长度除以速度

-define(MAX_PARTICIPANT_NUM, 9).  %% 每边最大的参战人数
-define(MAX_MONSTER_NUM, 9).   %% 怪物阵型那最多5个怪

-define(A_GROUP_HALLOWS_POS, 31).       %% A方圣器位置
-define(B_GROUP_HALLOWS_POS, 32).       %% A方圣器位置
-define(HALLOWS_ACTION_ROUND, 3).       %% 圣器出手回合

-define(A_GROUP_SPRITE_POS, 41).        %% A方精灵位置
-define(B_GROUP_SPRITE_POS, 42).        %% B方精灵位置

-define(A_GROUP_SYS_POS, 51).           %% A方系统单位位置
-define(B_GROUP_SYS_POS, 52).           %% B方系统单位位置

-define(READY_TIMEOUT, ?sec_ms(5)).         %% 准备的超时时间
-define(LOAD_MAP_TIMEOUT, 1).               %% 加载地图的超时时间
-define(DEFAULT_MIN_PLAY_TIME, 100).        %% 默认的最小播放时间
-define(COMBAT_DRAMA_TIMEOUT, 3 * 60).      %% 剧情超时时间
-define(NEXT_ROUND_TIME, 700).              %% 下一回合时间

-define(NORMAL_SKILL_ID, 10001).    %% 默认的普攻

%% 不同战斗选技能的超时时间不一样

-define(FIRST_AUTO_TIMEOUT, ?sec_ms(1)).         %% 第一次 自动的时候有个时间可以给切到手动
-define(PLAY_TIMEOUT, ?sec_ms(35)).              %% 播放的超时时间
-define(ROUND_BEGIN_PLAY_TIMEOUT, ?sec_ms(15)).         %% 默认的最小回合开始的播报超时时间
-define(BASE_DATA, 1000).      %% 数值基数
-define(RECONNECT_READY_TIMEOUT, ?sec_ms(10)).      %% 重连准备好的超时

-define(FIGHT_TYPE_ROLE, 1).      %% 角色
-define(FIGHT_TYPE_PARTNER, 2).   %% 伙伴
-define(FIGHT_TYPE_MON, 3).       %% 怪物
-define(FIGHT_TYPE_HALLOWS, 4).   %% 圣器
-define(FIGHT_TYPE_SPRITE, 5).    %% 精灵
-define(FIGHT_TYPE_SYS, 6).       %% 系统(隐藏单位）

%% 战斗类型
-define(COMBAT_TYPE_TEST, 1).                %% 测试
-define(COMBAT_TYPE_ARENA, 2).               %% 竞技场
-define(COMBAT_TYPE_CHAPTER, 3).             %% 剧情副本
-define(COMBAT_TYPE_BOSS, 4).                %% BOSS
-define(COMBAT_TYPE_WORLD_BOSS, 5).          %% 世界BOSS
-define(COMBAT_TYPE_ADVENTURE, 6).           %% 神界冒险
-define(COMBAT_TYPE_TOWER, 7).               %% 星命塔
-define(COMBAT_TYPE_PK, 8).                  %% 切磋
-define(COMBAT_TYPE_GUILD_DUN, 9).           %% 联盟副本
-define(COMBAT_TYPE_ARENA_CHAMPION, 10).     %% 竞技场冠军赛
-define(COMBAT_TYPE_ENDLESS, 11).            %% 无尽试炼
-define(COMBAT_TYPE_HOLIDAY_BOSS, 12).       %% 活动BOSS
-define(COMBAT_TYPE_ESCORT, 13).             %% 萌兽夺宝
-define(COMBAT_TYPE_DUN_STONE, 14).          %% 宝石副本
-define(COMBAT_TYPE_ZS_WAR, 15).             %% 众神战场
-define(COMBAT_TYPE_GUILD_WAR, 16).          %% 联盟战
-define(COMBAT_TYPE_PRIMUS, 17).             %% 神殿-最强仙尊
-define(COMBAT_TYPE_SKY_LADDER, 18).         %% 跨服天梯
-define(COMBAT_TYPE_EXPEDITION, 21).         %% 远征
-define(COMBAT_TYPE_HOLIDAY_MAKE, 22).       %% 元宵活动BOSS
-define(COMBAT_TYPE_ARENA_ELITE, 23).        %% 精英赛常规赛
-define(COMBAT_TYPE_ARENA_ELITE_KING, 24).   %% 精英赛常规赛
-define(COMBAT_TYPE_ELEMENT_TEMPLE, 25).     %% 元素神殿
-define(COMBAT_TYPE_DIAL_PARTNER, 26).       %% 英雄试玩
-define(COMBAT_TYPE_DIAL_DUN_HEAVEN, 27).    %% 天界副本
-define(COMBAT_TYPE_ARENA_CLUSTER, 28).      %% 跨服竞技场
-define(COMBAT_TYPE_HOLIDAY_BOSS_NEW, 29).   %% 新活动BOSS
-define(COMBAT_TYPE_ADVENTURE_MINE, 30).     %% 矿战
-define(COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, 31).  %% 周冠军赛
-define(COMBAT_TYPE_HOLIDAY_TERM_BEGINS_ORDER, 32).  %% 开学副本 关卡怪物
-define(COMBAT_TYPE_HOLIDAY_TERM_BEGINS_BOSS, 33).  %% 开学副本 Boss
-define(COMBAT_TYPE_GUILD_SECRET_AREA_BOSS, 34).  %% 公会秘境 Boss
-define(COMBAT_TYPE_ARENA_TEAM, 35).         %% 组队竞技场
-define(COMBAT_TYPE_TRAINING_CAMP, 36).         %% 新手训练营
-define(COMBAT_TYPE_ARENA_PEAK_CHAMPION, 37). %% 巅峰冠军赛
-define(COMBAT_TYPE_SECRET_DUN, 38).         %% 位面
-define(COMBAT_TYPE_HOLIDAY_NIAN, 39).         %% 年兽
-define(COMBAT_TYPE_PLANES, 40).             %% 位面改版
-define(COMBAT_TYPE_VALENTINE_BOSS, 41).  %% 情人节boss
-define(COMBAT_TYPE_HOLIDAY_ARENA_TEAM, 42).  %% 活动组队竞技场
-define(COMBAT_TYPE_PRACTISE_TOWER, 43).  %% 英灵武神殿
-define(COMBAT_TYPE_MONOPOLY_MAPS_ONE, 101).  %% 大富翁第一阶段
-define(COMBAT_TYPE_MONOPOLY_MAPS_TWO, 102).  %% 大富翁第二阶段
-define(COMBAT_TYPE_MONOPOLY_MAPS_THREE, 103).  %% 大富翁第三阶段
-define(COMBAT_TYPE_MONOPOLY_MAPS_FOUR, 104).  %% 大富翁第四阶段
-define(COMBAT_TYPE_MONOPOLY_DUNGEONS, 105).  %% 万圣奇境boss
-define(COMBAT_TYPE_DRAMA, 109).             %% 剧情战斗

-define(COMBAT_ALL_PVP_TYPE, [?COMBAT_TYPE_ARENA, ?COMBAT_TYPE_ARENA_CHAMPION, ?COMBAT_TYPE_SKY_LADDER, ?COMBAT_TYPE_ARENA_ELITE, ?COMBAT_TYPE_ARENA_ELITE_KING, ?COMBAT_TYPE_ARENA_CLUSTER]).  %% 所有pvp的战斗类型

%% 播放/分享录像类型
-define(COMBAT_TYPE_CHARE_LIST, [?COMBAT_TYPE_PLANES]).

-define(COMBAT_GROUP_A, 1).    %% a 方
-define(COMBAT_GROUP_B, 2).    %% b 方

%% 战斗结果
-define(COMBAT_RESULT_WIN, 1).                %% 胜利
-define(COMBAT_RESULT_LOSE, 2).               %% 失败
-define(COMBAT_RESULT_DRAW, 3).               %% 平局


%% 战斗结束后触发的事件
-define(EVENT_TYPE_DUN_HERO, 8).                 %%  伙伴地下城

%%
-define(COMBAT_BUFF_ACTION_ADD, 1).           %% 增加buff
-define(COMBAT_BUFF_ACTION_REMOVE, 2).        %% 移除buff
-define(COMBAT_BUFF_ACTION_EFFECTIVE, 3).     %% 生效buff
-define(COMBAT_BUFF_ACTION_SHOW, 4).          %% 仅仅为了客户端做表现
-define(COMBAT_BUFF_ACTION_ADD_NO_SHOW, 5).   %% 增加buff不飘字(主要是为了客户端增加buff图标，不飘字。 在复活时会使用)
-define(COMBAT_BUFF_ACTION_FETCH, 6).         %% 被盗取buff
-define(COMBAT_BUFF_ACTION_LOSE_HP, 7).       %% 仅仅为了客户端做表现漂血

-define(COMBAT_BUFF_CHANGE_HP, 1).        %% buff改变血量

-define(COMBAT_SUB_EFFECT_TYPE_DARK_HURT, 1).          %% 暗伤，改变气血上限
-define(COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, 2).   %% 护盾，吸收伤害

%% 战斗超时回合
-define(MAX_ROUND_OF_GROUP, 999).           %% 战斗一方的回合达到这个回合的时候，战斗结束，两边都失败
-define(ROUND_TO_NOTICE_END, 95).           %% 一方达到这个回合之后，通知战斗快结束

-define(GOLD_TO_REVIVE, 100).     %% 战斗复活需要的钻石

%% fight object 的额外数据
-define(FIGHT_OBJECT_EXTRA_HALO, 1).   %% 光环
-define(FIGHT_OBJECT_EXTRA_CLOTHES, 2).   %% 时装
-define(FIGHT_OBJECT_EXTRA_HALLOWS_LUCKY, 3).   %% 神器幸运值
-define(FIGHT_OBJECT_EXTRA_HALLOWS_SEAL, 4).    %% 神器圣印值
-define(FIGHT_OBJECT_EXTRA_SKIN, 5).       %% 皮肤
-define(FIGHT_OBJECT_EXTRA_EQM, 6).       %% 装备信息
-define(FIGHT_OBJECT_EXTRA_ARTIFACTS, 7).       %% 符文信息
-define(FIGHT_OBJECT_EXTRA_HOLYEQM, 8).       %% 神装信息
-define(FIGHT_OBJECT_EXTRA_HALLOWS_REFINE, 9).    %% 神器精炼等级
-define(FIGHT_OBJECT_EXTRA_RESONATE, 10).     %% 是否为限时英雄
-define(FIGHT_OBJECT_EXTRA_RESNATE_LEV, 11).     %% 共鸣前的等级

-define(COMBAT_AUTO_WATCH_MODEL_NORAML, 0).  %% 进入战斗直接进入观战
-define(COMBAT_AUTO_WATCH_MODEL_IN_UI, 1).   %% 进入战斗时如果在指定UI中则进入观战

%% 常量
-define(COMBAT_BUFF_NO_EXPRESSION, [503201, 503202, 503203]).   %% 不飘字的被动加buff技能

-record(combat_role, {
    id = {0, <<>>},
    pid = none,
    conn_pid = none,
    name = <<>>,
    gid = {0, <<>>},
    gname = <<>>,
    is_auto = true,
    is_ready = false,                     %%
    is_play_over = false,                 %% 是否播放完，每个回合开始的时候都要设成false
    is_offline = false,                   %% 是否掉线
    group = 0,
    auto_watch_model = 0,                 %% 自动观战方式
    lev = 0,
    face_id = 0,                          %% 头像Id
    watching = 1,                         %% 参与观战
    is_load_map_finish = false            %% 完成加载地图
}).

%% 战斗中的角色
-record(fight_object,{
    master_id = {0, <<>>} %% 对应的拥有者的角色ID, 如果这个object 是好有的，则master_id 是好友的id
    , master_pid = none
    , object_type = 0     %% 参战者类型
    , object_id = 0 :: integer()             %% 角色ID或NpcId或伙伴Id
    , object_bid = 0            %% 角色ID或NpcBaseId或伙伴BaseId
    , is_clone = 0              %% 对type是玩家有效， 异步pvp用
    , is_auto = 0               %% 对type是玩家有效
    , is_leader = 0
    , host_bid = 0              %% 战斗怪宿主的场景怪BaseId
    , object_name = <<>>        %%
    , is_awake = 0              %% 觉醒次数
    , star = 0
    , sex = 0
    , career = 0         %% 职业
    , lev = 0            %% 等级
    , face_id = 0    %% 角色头像id
    , hp = 1             %% 当前血量
    , hp_max = 1         %% 血量上限
    , pos = 0                %% 站位位置
    , round = 0                 %% 回合
    , wave_round = 0            %% 波数回合
    , distance = 0              %% 已经跑的距离
    , rand_speed = 0             %% 随机速度
    , init_attr 
    , base_attr
    , fight_attr = #attr{}
    , active_skills = [] ::[#skill_data{}]       %% skill_data
    , passive_skills = [] :: [#skill_data{}]
    , skill_order = [] :: [#skill_data{}]      %% 出招序列，自动出招的时候，默认按这个顺序来
    , buff_list = []            %% [#combat_buff{}]
    , owner_id = {0, <<>>}              %% 这个id是发起战斗的角色id
    , passive_effects_of_skill = []::[#effect_data{}]
    , is_boss = false
    , is_strong_partner = ?false     %% 是不是强势英雄
    , quality = 0     %% 英雄品质
    , initial_hp_max = 0
    , extra_data = []          %% 光环/时装等加成
    , awaken_type = 0          %% 觉醒阶数
    , camp_type = 0            %% 阵营
    , power = 0                %% 战力
    , replay                   %% 录像对象
    , hallows_looks = []        %% 已有神器幻化的ID
    , sprites = []             %% 布置的精灵
    , guild_break_power = 0    %%公会突破技能增加的战力
}).



-record(combat_buff, {
    id            %% buff的唯一id
    , bid
    , actor       %% 谁施加的
    , group
    , end_round
    , buff_result_type    %%% 效果类型， 眩晕，沉默， 持续伤害， 护盾 等等
    , positive_or_negative % 增益 或 减益
    , buff_result = []
    , join_num    %% 叠加层数
    , can_reduce
    , lev
    , probability = 1000
    , clean_when_dead = true
    , hit_count = 0      %% 被打次数， 被打次数如果超过配置次数，这个buff消失
    , is_show = true
    , wave = 1           %% 加buff时波数
    , group_pro = 0      %% 优先级
}).

-record(combat,{
    type = 0,          %% 战斗类型
    attack_list = [] :: [#fight_object{}],
    defend_list = [] :: [#fight_object{}],
    combat_roles = [] :: [#combat_role{}],        %% 参与这场战斗玩家
    formation = []    :: [{pos_integer(), pos_integer(), pos_integer()}],
    on_combat_begin,
    on_combat_end,
    on_role_combat_end,         %% 在role进程调用 apply(M,F, [Role, CombatResult|A]) F 返回 {ok, Role} | {ok, Role, #{}},
    state_end_time = 0,         %% 超时结束时间
    round_countdown = 0,        %% 回合倒计时  秒
    min_play_time = 0,          %% 技能播报最短播放时间
    take_action = {},           %% 在in_round_begin_play 收到的 take_action 缓存起来，等到 in_action的时候用
    ext_args = [],              %% 附加参数列表
    wave = 1,                   %% 当前第几波
    total_wave = undefined,     %% 客户端显示波数用，如果这个地方有值，则用这个地方的数值，如果没有，则用multi_wave_defend 的长度
    multi_wave_defend = [],             %% [[#fight_object{}]]
    combat_result,
    is_pause = false:: false | {true, integer()},    %% 保存暂停的时间
    combat_map = 0,              %% 默认的战斗背景场景
    combat_drama,                    %% 战斗剧情数据
    target_role_name = <<>>,
    is_combat_end = {combat_util, is_combat_end, []},   %% 如果这个地方有函数，就用这个函数判断这场战斗是否胜利,没有就用默认的
    end_time = 0,
    begin_time = 0,
    watching_roles = [],
    is_skip = 0,               %% 是否跳过战斗
    round = 0,                 %% 回合
    is_robot = 0,
    select_buff_callback,      %% buff选择回调
    terminate_func,            %% 战斗进程结束回调
    attack_power = 0,          %% 进攻方战力
    defend_power = 0,          %% 防守方战力
    replay_info,                %% 录像信息
    other_arge = []                %% 主要是拿来保存结算时使用的参数

}).

-record(partner_hurt, {master_id, id, bid, star, lev, camp_type, dps, cure, ext_data = [], be_hurt = 0}).

%% 某些玩法如果对战斗结果的数据有要求，可以在这个地方加
-record(combat_result, {
    %% 战斗结果
    result                      :: ?COMBAT_RESULT_WIN | ?COMBAT_RESULT_LOSE
    %% 死亡怪物数量
    ,dead_monster_num = 0
    ,wave_num = 0
    ,dead_partner = []         %% 这场战斗中，自己死亡的伙伴id（若涉及到好友雇佣的战斗，会把好友雇佣的伙伴ID也计算进来，最好重新启用一个字段）
    ,replay_id = 0
    ,a_stat_info = []         %% #{}
    ,b_stat_info = []         %% #{}
    ,end_type = normal :: normal | quit     %% quit 是玩家主动退出的
    ,opponent_id = {0, <<>>}     %% 对手ID
    ,total_hurt = 0
    ,action_count = 0            %% a 这边的出手次数
    ,group_a_num = 0
    ,hurt_statistics_a = []        %% 己方伤害统计
    ,curt_statistics_a = []        %% 己方治疗统计
    ,hurt_statistics = []        %% 伤害统计
    ,replay_info = []
    ,combat_pid = 0

    ,a_halo_dizzy_num = 0         %% 己方神器眩晕人数统计 [{dizzy, Num}|_]
    ,a_max_num_def = 0            %% 己方最大伙伴数量差值
    ,a_control_info = []          %% 己方各个回合控制情况 [{round, num}|_]
    ,a_kill_info = []             %% 己方每次击杀时统计击杀数量

    ,a_continue_hurt = []         %% 统计a方中毒/流血/灼烧的伤害量
    ,a_revive_info = []           %% 统计a方复活信息 [{1, num}, {2, num}]
    ,a_dodge_count = 0            %% 统计a方闪避次数
    ,a_anti_kill_count = 0        %% 统计a方反伤击杀次数
    ,a_halo_kill_count = 0        %% 统计a方神器击杀次数
    ,a_fire_buff_num = 0          %% 统计a方最大灼烧叠加数


    ,hurt_statistics_b = []        %% 己方伤害统计
    ,curt_statistics_b = []        %% 己方治疗统计
    ,b_halo_dizzy_num = 0         %% 己方神器眩晕人数统计 [{dizzy, Num}|_]
    ,b_max_num_def = 0            %% 己方最大伙伴数量差值
    ,b_control_info = []          %% 己方各个回合控制情况 [{round, num}|_]
    ,b_kill_info = []             %% 己方每次击杀时统计击杀数量

    ,b_continue_hurt = []         %% 统计a方中毒/流血/灼烧的伤害量
    ,b_revive_info = []           %% 统计a方复活信息 [{1, num}, {2, num}]
    ,b_dodge_count = 0            %% 统计a方闪避次数
    ,b_anti_kill_count = 0        %% 统计a方反伤击杀次数
    ,b_halo_kill_count = 0        %% 统计a方神器击杀次数
    ,b_fire_buff_num = 0          %% 统计a方最大灼烧叠加数

    ,is_balance = 0               %% 本场战斗是否启动了天平模式

    ,a_sprite_kill_count = 0      %% 统计a方精灵击杀次数
}).



-record(mon_ai,{
    bid
    ,name
    ,ai
    ,is_loop
    ,condition = []
    ,rate
    ,skill_target = false
    ,skill_id
    ,talk_target = none
    ,talk_content = <<>>
}).


%% .........................................................
%% ..................传给客户端用的 ..................
%% .........................................................

%% 战斗行为播放数据
-record(skill_play, {
    order
    , actor             %% 攻击者的位置
    , target %% 防御者的位置,  有可能是0, 具体目标在 effect_play里面
    , skill_bid = 0       %% 技能ID
    , talk_pos = 0
    , talk_content = <<>>
    , effect_play = []   %% [#effect_play{}]
}).


%% 播放数据
-record(effect_play, {
    order
    , actor             %% 攻击者的位置
    , target = 0      %% 目标唯一位置
    , effect_bid = 0   %%
    , is_hit = 1     %% 是否命中
    , is_crit = 0    %% 是否暴击
    , hp_changed = 0 %% 正的就是加血， 负的就是减多少血
    , hp = 0
    , buff_list = [] %%
    , summon_list = []
    , distance = -1
    , is_dead = ?false    %% 是否死亡
    , sub_effect_play_list = []  %% [#sub_effect_play{}]
    , is_blind = ?false
    , skill_bid_of_effect = 0
    , actor_hp_changed = 0
    , actor_is_dead = 0
    , aid_actor = 0        %% 援护者的位置
    , total_hurt = 0
    , hurt_reward = []
    , camp_restrain = 0
}).

-record(sub_effect_play, {
    sub_target = 0
    ,sub_effect_id = 0
    ,sub_hp_changed = 0
    ,sub_distance = -1
    ,sub_is_hit = 1
    ,sub_skill_id = 0
    ,extra_effect = []

}).

%% buff播放数据
-record(buff_play, {
    target = 0      %% 目标唯一位置
    , buff_bid = 0     %%
    , end_round = 0     %% 结束回合
    , remain_round = 0     %% 叠加层数
    , action_type = 0     %% 作用类型  1 增加 2 移除
    , change_type = 0      %% 改变类型  1 血量
    , change_value = 0
    , is_dead = 0
    , id = 0     %% buff 的唯一id
    , id2 = 0     %% buff 的唯一id
}).

-record(fight_object_p, {
    pos = 0
    ,group = 0
    ,owner_id = 0
    ,owner_srv_id = <<>>
    ,object_type = 0
    ,object_id = 0
    ,object_bid = 0
    ,is_awake = 0
    ,star = 0
    ,object_name = <<>>
    ,sex = 0
    ,career = 0
    ,lev = 0
    ,hp = 0
    ,hp_max = 0
    ,face_id = 0
    ,round = 0
    ,skills = []     %% [#skill_p{}]
    ,is_strong_partner = ?false
    ,extra_data = []
    ,camp_type = 0
    ,sprites = []
}).

-record(skill_p, {
    skill_bid = 0
    ,end_round = 0
}).

-record(combat_order_p, {
    pos = 0
    ,distance = 0
    ,group = 0   %% a 还是 b
}).

-record(exp_reward_p, {object_type, object_id = 0, srv_id = <<>>, career = 0, sex = 0,
    old_lev, old_exp, new_lev, new_exp, is_die = 0, assets_reward}).

-record(assets_reward_p,{type, val}).

-record(item_reward_p, {bid, is_bind, num}).

%% 战斗剧情数据
-record(combat_drama, {
            %% 角色ID
            id
            %% 下一状态
            , next
            %% 超时
            , timeout = infinity
            %% 状态起始时间(erlang:timestamp())
            , ts
            %% 胜利者
            , winner
            %% 正在播放的剧情列表[DramaId]
            , play_list = []         :: [pos_integer()]
            %% 战斗中进行的剧情列表
            , combat_list = []       :: [tuple()]
            %% 引导
            , guide_list = []        :: [pos_integer()]
           }
       ).

-endif.
