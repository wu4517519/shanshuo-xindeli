%%----------------------------------------------------
%% 开学副本
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_TERMS_BEGINS_VER, 1).     %% 关卡版本号
-define(HOLIDAY_TERM_BEGINS_BOSS_VER, 1).     %% Boss版本号
-define(HOLIDAY_TERM_BEGINS_BOSS_RANK_VER, 1).     %% Boss伤害排行榜版本号
-define(HOLIDAY_TERM_BEGINS_BOSS_RANK_ROLE_VER, 1).     %% Boss伤害排行榜玩家信息版本号

%% 试卷收集奖励状态
-define(holiday_term_begins_boss_reward_not, 0).  %% 不可领取
-define(holiday_term_begins_boss_reward_act, 1).  %% 可领取
-define(holiday_term_begins_boss_reward_take, 2). %% 已领取

-define(holiday_term_begins_all_order, 20). %% 总关卡数
-define(holiday_term_begins_difficulty_order, 5). %% 每个难度关卡数

%% 开学副本关卡信息
-record(m_holiday_term_begins, {
    ver = ?M_HOLIDAY_TERMS_BEGINS_VER
    ,camp_id = 0        %% 当前活动id
    ,round = 0          %% 当前的轮次
    ,round_endtime = 0  %% 本轮结束时间
    
    ,difficulty = 0     %% 当前难度id
    ,order_id = 1       %% 关卡id
    ,order_endtime = 0  %% Boss开启时间
    ,fight_count = 0          %% 今日可挑战次数
    ,buy_count = 0      %% 今日购买挑战次数
    ,order_hp = []      %% 当前怪物血量信息[{id, hp, hp_max}|...]
    ,submit_paper = 0   %% 当前提交的试卷数
    ,paper_reward = []       %% 提交试卷奖励[{奖励id，领取状态}|...]
    
    ,boss_endtime = 0   %% Boss结束时间
    ,boss_dps = 0       %% 对boss伤害
    ,boss_dps_list = [] %% BOSS的伤害列表
    ,all_boss_dps = 0   %% 对boss总伤害
    ,best_partner_id = 0 %% 最佳输出伙伴ID
    ,hurt_statistics = []  %% BOSS伤害输出
}).

%% 开学副本Boss信息
-record(holiday_term_begins_boss, {
    var = ?HOLIDAY_TERM_BEGINS_BOSS_VER
    ,id = 0              %% BossID
    ,unit_id = 0         %% 怪物ID
    ,boss_endtime = 0   %% Boss结束时间
    ,boss_hp = []        %% boss血量 [{id, hp, hp_max}]
    ,dps = 0             %% 产生的总DPS
    ,buff_lev = 0        %% Buff加成百分比（扩大100倍）
    ,paper_num = 0         %% 击杀时的人数
    ,reward = []           %% 挑战奖励
    ,kill_reward = []      %% 击杀奖励
    ,is_kill = 0           %% 是否已发放击杀奖励
    ,boss_id = 0           %% BOSSId
}).

%% boss伤害排行榜玩家信息
-record(holiday_term_begins_boss_rank_role, {
    var = ?HOLIDAY_TERM_BEGINS_BOSS_RANK_ROLE_VER
    ,rank = 0             %% 排名
    ,r_id = {0, <<>>}     %% 玩家ID
    ,name = <<>>          %% 玩家名
    ,boss_id = 0          %% boss_id
    ,all_dps = 0          %% 总dps
    %% 头像框基础id
    ,avatar_bid = 0
    %% 等级
    ,lev = 0           ::non_neg_integer()
    %% 联盟名
    ,family_name = <<>>  ::bitstring()
    %% 头像ID
    ,face_id = 0       ::non_neg_integer()
    %% 战力
    ,power = 0          ::non_neg_integer()
    %% 伤害达成时间
    ,time = 0
}).

%% 竞技排行信息
-record(holiday_term_begins_boss_rank, {
    rank = 0               %% 排名
    ,id = {0, <<>>}        %% 角色ID
    ,all_dps = 0           %% 伤害
}).