%%----------------------------------------------------
% 众神战场数据结构
% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(zs_war_type_local, 1).      %% 本服类型
-define(zs_war_type_group, 2).      %% 小组跨服

%% 状态
-define(zs_war_status_idel, 0).    %% 空闲
-define(zs_war_status_ready, 1).   %% 准备
-define(zs_war_status_match, 2).   %% 正式

-define(zs_war_camp_a, 1).        %% 阵营A
-define(zs_war_camp_b, 2).        %% 阵营B

-define(zs_war_role_status_normal, 0). %% 正常
-define(zs_war_role_status_combat, 1). %% 战斗中
-define(zs_war_role_status_stop, 2).   %% 眩晕中

-define(zs_war_first_timeout, 10).          %% 初次进入时间
-define(zs_war_move_tick, 1000).            %% 移动时间(毫秒)
-define(zs_war_move_timeout, 2).            %% 移动超时(秒)
-define(zs_war_move_upspeed_timeout, 1).    %% 加速移动超时(秒)
-define(zs_war_combat_win_timeout, 5).      %% 战斗胜利CD
-define(zs_war_combat_lose_timeout, 7).     %% 战斗失败CD

-define(zs_war_skill_eff_upspeed, 1).  %% 加速
-define(zs_war_skill_eff_def,     2).  %% 免疫防御
-define(zs_war_skill_eff_stop,     3). %% 眩晕

-define(zs_war_pos_y_list, [1,2,3]).
-define(zs_war_a_pos_x_list, [
    2,3,4,5
]).
-define(zs_war_b_pos_x_list, [
    14,13,12,11
]).
-define(zs_war_a_pos_x_start, 2).     %% A方复活点
-define(zs_war_b_pos_x_start, 14).    %% B方复活点
-define(zs_war_a_pos_x_end, 14).      %% A方复活点
-define(zs_war_b_pos_x_end, 2).       %% B方复活点
-define(zs_war_move_pos, 1).          %% 每次移动格子数

%% 众神角色信息
-record(zs_war_role, {
    %% 角色ID
    id = {0, <<>>}          :: {non_neg_integer(), bitstring()}
    %% 角色PID
    ,pid = 0                :: 0|pid()
    %% 名称
    ,name = <<>>            :: bitstring()
    %% 战区pid 
    ,zone_pid = 0           :: 0|pid()
    %% 战区id 
    ,zone_id = 0            :: non_neg_integer()
    %% 联盟ID
    ,gid = {0, <<>>}        :: {non_neg_integer(), bitstring()}
    %% 联盟名
    ,gname = <<>>           :: bitstring()
    %% 分组
    ,group = 0              :: non_neg_integer()
    %% 阵营
    ,camp = 0               :: non_neg_integer()
    %% 等级
    ,lev = 0                :: non_neg_integer()
    %% 性别
    ,sex = 0                :: 0..2
    %% 头像
    ,face = 0               :: non_neg_integer()
    %% 头像框
    ,avatar_id = 0          :: non_neg_integer()
    %% 外观ID
    ,lookid = 0             :: non_neg_integer()
    %% 战力
    ,power = 0              :: non_neg_integer()
    %% 历史最高战力
    ,max_power = 0          :: non_neg_integer()
    %% 竞技场排名
    ,arena_rank = 0         :: non_neg_integer()
    %% 位置X
    ,pos_x = 0              :: non_neg_integer()
    %% 位置Y
    ,pos_y = 0              :: non_neg_integer()
    %% 积分
    ,score = 0              :: non_neg_integer()
    %% 战斗次数
    ,num = 0                :: non_neg_integer()
    %% 连胜次数
    ,win = 0                :: non_neg_integer()
    %% 累计胜利次数
    ,win_acc = 0            :: non_neg_integer()
    %% 最佳连胜
    ,win_best = 0           :: non_neg_integer()
    %% 连败次数
    ,lose = 0               :: non_neg_integer()
    %% 累计失败次数
    ,lose_acc = 0           :: non_neg_integer()
    %% 平局次数
    ,draw = 0               :: non_neg_integer()
    %% 角色状态
    ,status = 0             :: non_neg_integer()
    %% 特效
    ,effect = 0             :: non_neg_integer()
    %% 跑图循环次数
    ,move_num = 0           :: non_neg_integer()
    %% 移动CD时间
    ,move_cd_time = 0       :: non_neg_integer()
    %% 战斗冷却时间
    ,combat_cd_time = 0     :: non_neg_integer()
    %% 最后战斗
    ,combat_role_id = {0,<<>>} :: tuple()
    %% 开始时间
    ,start_time = 0         :: non_neg_integer()
    %% 阵法
    ,formation_type = 0     :: non_neg_integer()
    %% 伙伴阵法
    ,pos_info = []          :: list()
    %% 伙伴血量
    ,partner_hp = []        :: list()
    %% 是否在相应的UI中
    ,in_ui = 0              :: 0..1
    %% 技能使用情况{Id,CdTime,UseNum}
    ,skill_list = []        :: list()
    %% 技能效果[EffId]
    ,skill_effect = []      :: list()
    %% 是否机器人
    ,is_robot = 0           :: 0..1
    %% 机器人ID
    ,robot_id = 0           :: non_neg_integer()
    %% 累积奖励
    ,items = []             :: list()
    %% 战斗次数奖励领取情况
    ,cnum_list = []         :: list()
    %% 胜利次数奖励领取情况
    ,win_list = []          :: list()
}).

%% 战区信息
-record(zs_war_zone, {
    group = 0           :: non_neg_integer()   %% 组
    ,zone = 0           :: non_neg_integer()   %% 区号
    ,num = 0            :: non_neg_integer()   %% 人数
    ,pid = 0            :: pid()                %% PID
}).

%% 守卫信息
-record(zs_war_guard, {
    id = 0              :: non_neg_integer()  %% ID
    ,camp = 0           :: non_neg_integer()  %% 阵营
    ,bid = 0            :: non_neg_integer()  %% 单位ID
    ,pos_x = 0          :: non_neg_integer()  %% X格子
    ,pos_y = 0          :: non_neg_integer()  %% Y格子
    ,status = 0         :: non_neg_integer()  %% 状态
    ,hp = 0             :: non_neg_integer()  %% 当前血量
    ,max_hp = 0         :: non_neg_integer()  %% 最大血量
}).

%%------------------- 配置数据 --------------

%% 技能数据
-record(zs_war_skill_data, {
    id = 0          :: non_neg_integer()
    ,camp = 1       :: 1..2
    ,name = <<>>    :: bitstring()
    ,cd = 0         :: non_neg_integer()
    ,free = 0       :: non_neg_integer()
    ,loss = []      :: list()
    ,effect = []    :: list()
}).

%% 守卫信息
-record(zs_war_guard_data, {
    id = 0              :: non_neg_integer()  %% ID
    ,camp = 0           :: non_neg_integer()  %% 阵营
    ,bid = 0            :: non_neg_integer()  %% 单位ID
    ,pos_x = 0          :: non_neg_integer()  %% X格子
    ,pos_y = 0          :: non_neg_integer()  %% Y格子
    ,max_hp = 0         :: non_neg_integer()  %% 最大血量
    ,diff_hp = 0        :: non_neg_integer()  %% 血量差变身
    ,role_attr = []     :: list()             %% 变身个人属性
    ,camp_attr = []     :: list()             %% 变化阵容属性
    ,time = 0           :: non_neg_integer()  %% 变身持续时间
    ,cd = 0             :: non_neg_integer()  %% 变身cd
}).
