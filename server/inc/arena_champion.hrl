%%----------------------------------------------------
%% 竞技场冠军赛
%% @author whjing2011@gmail.com
%%----------------------------------------------------

%% 时间定义
-define(arena_champion_time_score_start, arena_champion_data:get_const(time_score_start)).              %% 选拔赛开始时间
-define(arena_champion_time_score_ready, arena_champion_data:get_const(time_score_ready)).              %% 选拔赛准备时间
-define(arena_champion_time_score_guess, arena_champion_data:get_const(time_score_guess)).              %% 选拔赛下注时间
-define(arena_champion_time_score_fight, arena_champion_data:get_const(time_score_fight)).              %% 选拔赛战斗时间
-define(arena_champion_time_champion_ready, arena_champion_data:get_const(time_champion_ready)).        %% 32强冠军赛准备时间
-define(arena_champion_time_champion_guess, arena_champion_data:get_const(time_champion_guess)).        %% 32强冠军赛下注时间
-define(arena_champion_time_champion_fight, arena_champion_data:get_const(time_champion_fight)).        %% 32强冠军赛战斗时间
-define(arena_champion_time_champion_end, arena_champion_data:get_const(time_champion_end)).            %% 冠军赛结束时间

-define(arena_champion_base_power, arena_champion_data:get_const(base_power)).                 %% 基本战力
-define(arena_champion_base_lev, arena_champion_data:get_const(base_lev)).                     %% 基本等级
-define(arena_champion_base_score, arena_champion_data:get_const(base_score)).                 %% 基本积分

-define(arena_champion_max_group, 1).    %% 选拔赛分组数
-define(arena_champion_max_num, 128).    %% 抽取参赛人数

%% 各阶段回合场次
-define(arena_champion_max_round_score, 6).  %% 选拔赛场次
-define(arena_champion_max_round_32, 3).     %% 32强场次
-define(arena_champion_max_round_4, 2).      %% 4强场次

%% 回合状态
-define(arena_champion_round_status_ready, 1).   %% 准备
-define(arena_champion_round_status_guess, 2).   %% 竞猜
-define(arena_champion_round_status_fight, 3).   %% 对战

-define(arena_champion_step_score, 1).           %% 选拔赛阶段
-define(arena_champion_step_32, 32).             %% 32强阶段
-define(arena_champion_step_4, 4).               %% 4强阶段

-define(arena_champion_robot_srvid, <<>>).       %% 机器人服务器ID

%%%%%%%%%%%%%%%%%%%%%%%%%todo:跨服冠军赛常量
-define(arena_cluster_champion_season_start, arena_cluster_champion_data:get_const(season_start)).                      %% 赛季开始时间
-define(arena_cluster_champion_season_end, arena_cluster_champion_data:get_const(season_end)).                          %% 赛季结束时间
-define(arena_cluster_champion_time_score_start, arena_cluster_champion_data:get_const(time_score_start)).              %% 选拔赛开始时间
-define(arena_cluster_champion_time_score_ready, arena_cluster_champion_data:get_const(time_score_ready)).              %% 选拔赛准备时间
-define(arena_cluster_champion_time_score_guess, arena_cluster_champion_data:get_const(time_score_guess)).              %% 选拔赛下注时间
-define(arena_cluster_champion_time_score_fight, arena_cluster_champion_data:get_const(time_score_fight)).              %% 选拔赛战斗时间
-define(arena_cluster_champion_time_champion_ready, arena_cluster_champion_data:get_const(time_champion_ready)).        %% 32强冠军赛准备时间
-define(arena_cluster_champion_time_champion_guess, arena_cluster_champion_data:get_const(time_champion_guess)).        %% 32强冠军赛下注时间
-define(arena_cluster_champion_time_champion_fight, arena_cluster_champion_data:get_const(time_champion_fight)).        %% 32强冠军赛战斗时间
-define(arena_cluster_champion_time_champion_end, arena_cluster_champion_data:get_const(time_champion_end)).            %% 冠军赛结束时间

-define(arena_cluster_champion_base_power, arena_cluster_champion_data:get_const(base_power)).                 %% 基本战力
-define(arena_cluster_champion_base_lev, arena_cluster_champion_data:get_const(base_lev)).                     %% 基本等级
-define(arena_cluster_champion_base_score, arena_cluster_champion_data:get_const(base_score)).                 %% 基本积分

-define(arena_cluster_champion_max_group, 1).    %% 选拔赛分组数
-define(arena_cluster_champion_max_num, 256).    %% 抽取参赛人数

%% 各阶段回合场次
-define(arena_cluster_champion_max_round_score, 6).  %% 选拔赛场次
-define(arena_cluster_champion_max_round_64, 3).     %% 64强场次
-define(arena_cluster_champion_max_round_8, 3).      %% 8强场次

-define(arena_cluster_champion_step_score, 1).           %% 选拔赛阶段
-define(arena_cluster_champion_step_64, 64).             %% 64强阶段
-define(arena_cluster_champion_step_8, 8).               %% 8强阶段

-define(arena_cluster_champion_robot_srvid, <<>>).       %% 机器人服务器ID

%%%%%%%%%%%%%%%%%%%%%%%%%todo:end

%%%%%%%%%%%%%%%%%%%%%%%%%todo:巅峰冠军赛常量
-define(arena_peak_champion_base_power, arena_cluster_champion_data:get_const(base_power)).                 %% 基本战力
-define(arena_peak_champion_base_lev, arena_cluster_champion_data:get_const(base_lev)).                     %% 基本等级
-define(arena_peak_champion_base_score, arena_cluster_champion_data:get_const(base_score)).                 %% 基本积分

-define(arena_peak_champion_max_group, 1).    %% 选拔赛分组数
-define(arena_peak_champion_max_num, 256).    %% 抽取参赛人数

%% 各阶段回合场次
-define(arena_peak_champion_max_round_score, 6).  %% 选拔赛场次
-define(arena_peak_champion_max_round_256, 2).     %% 64强场次
-define(arena_peak_champion_max_round_64, 3).     %% 64强场次
-define(arena_peak_champion_max_round_8, 3).      %% 8强场次

-define(arena_peak_champion_step_score, 1).           %% 选拔赛阶段
-define(arena_peak_champion_step_256, 256).         %% 256强阶段
-define(arena_peak_champion_step_64, 64).             %% 64强阶段
-define(arena_peak_champion_step_8, 8).               %% 8强阶段

%%%%%%%%%%%%%%%%%%%%%%%%%todo:end

%% 冠军赛状态信息
-record(champion_state, {
          round = 0               %% 回合
          ,round_status = 0       %% 回合状态(1:准备 2:竞猜 3:对战)
          ,step = 0               %% 赛程类型(0:未 1:选拔赛 32:32强 4:4强)
          ,step_status = 0        %% 阶段状态
          ,step_status_time = 0   %% 阶段距离开始/结束时间
          ,state_start_time = 0   %% 状态开始时间(毫秒级)
          ,state_end_time = 0     %% 状态开始时间(毫秒级)
          ,season_start_time = 0  %% 开始时间
          ,season_end_time = 0    %% 结束时间
         }).

%% 冠军赛参与成员信息
-record(arena_champion_role, {
    id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,lev = 0                    %%  等级 
    ,sex = 0                    %%  性别
    ,gid = {0, <<>>}            %%  联盟ID
    ,gname = <<>>               %%  联盟名称
    ,face = 0                   %%  头像
    ,max_power = 0              %%  最高战力
    ,power = 0                  %%  战力
    ,lookid = 0                 %%  形象ID
    ,old_rank = 0               %%  原循环赛排名
    ,old_score = 0              %%  原循环赛积分
    ,score = 0                  %%  (选拔赛)积分
    ,score_32 = 0               %%  (32强)积分
    ,rank = 0                   %%  排名
    ,avatar_id = 0              %%  头像框
    ,robot_id = 0               %%  机器人ID
    ,group = 0                  %%  组号
    ,group32 = 0                %%  32强组号
    ,combat_num = 0             %%  累计参战次数
    ,win = 0                    %%  胜利次数
    ,lose = 0                   %%  失败次数
    ,time = 0                   %%  阵法同步时间
    ,face_update_time = 0       %% 自定义头像更新时间
    ,face_file = <<>>           %% 自定义头像
    ,match_id = {0, <<>>}       %% 匹配到的玩家信息
}).

%% 冠军赛排名
-record(arena_champion_rank, {
    rank = 0        %% 名次
    ,id = {0, <<>>} %% 角色ID
    ,old_rank = 0   %%  原循环赛排名
    ,score = 0      %% 积分
    ,score_32 = 0               %%  (32强)积分
}).

%% 32强 比赛信息
-record(champion_32_pk, {
    pos = 0            %% 位置
    ,id = {0, <<>>}    %% 角色ID
    ,name = <<>>       %% 角色名
    ,lev = 0           %% 等级
    ,face = 0          %% 头像
    ,sex = 0           %% 性别
    ,max_power = 0     %% 最高战力
    ,ret = 0           %% 结果(0:未开始 1:胜利 2:失败)
    ,replay_id = 0     %% 录像ID
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 角色下注信息
-record(champion_bet, {
    id = {0, <<>>}      %% 角色ID
    ,bet = 0            %% 筹码
    ,logs = []          %% 下注日志
}).

%% 角色下注结果日志
-record(champion_bet_log, {
    id = 0           %% 日志ID #champion_pk.id
    ,rid = {0, <<>>} %% 投注ID
    ,target = 1      %% 竞猜目标 (1:A 2:B)
    ,bet = 0         %% 下注数量
    ,get_bet = 0     %% 获得数量
}).

%% 角色PK日志
-record(champion_role_log, {
    id = {0, <<>>}      %% 角色Id
    ,logs = []          %% 日志列表
}).

%% 竞猜战斗信息
-record(champion_pk, {
    id = 0                  %% 唯一ID
    ,step = 0               %% 阶段
    ,round = 0              %% 回合
    ,group = 0              %% 小组(32强后使用)
    ,score = 0              %% 获取积分
    ,is_guess = 1           %% 参与竞猜
    ,a_pos = 0              %% A位置
    ,a_id = {0, <<>>}       %% A方ID
    ,a_name = <<>>          %% A方名称
    ,a_lev = 0              %% A方等级
    ,a_gid = {0, <<>>}      %% A方联盟ID
    ,a_gname = <<>>         %% B方联盟
    ,a_face = 0             %% A方头像
    ,a_avatar_id = 0        %% A方头像框
    ,a_sex = 0              %% A方性别
    ,a_plist = []           %% A方伙伴信息
    ,a_bet = 0              %% A方获得押注
    ,a_power = 0            %% A方战力
    ,a_max_power = 0        %% A方最大战力
    ,a_robot_id = 0         %% A方机器人ID
    ,a_formation_type = 1   %% A方阵法类型
    ,a_formation_lev = 1    %% A方阵法等级
    ,a_time = 0             %% A方阵法同步时间
    ,b_pos = 0              %% B位置
    ,b_id = {0, <<>>}       %% B方ID
    ,b_name = <<>>          %% B方名称
    ,b_lev = 0              %% B方等级
    ,b_gid = {0, <<>>}      %% B方联盟ID
    ,b_gname = <<>>         %% B方联盟
    ,b_face = 0             %% B方头像
    ,b_avatar_id = 0        %% B方头像框
    ,b_sex = 0              %% B方性别
    ,b_plist = []           %% B方伙伴信息
    ,b_bet = 0              %% B方获得押注
    ,b_power = 0            %% B方战力
    ,b_max_power = 0        %% B方最大战力
    ,b_formation_type = 1   %% B方阵法类型
    ,b_formation_lev = 1    %% B方阵法等级
    ,b_robot_id = 0         %% B方机器人ID
    ,b_time = 0             %% B方阵法同步时间
    ,ret = 0                %% 结果(0:未打 1:A胜 2:B胜)
    ,replay_id = 0          %% 录像ID
    ,diff_power = 0         %% 战力差
    ,pk_rlist = []          %% 累计挑战列表

    ,a_sprite_lev = 0         %% 精灵等级
    ,a_sprites = []           %% 设置的精灵[{pos, bid}...]
    ,b_sprite_lev = 0         %% 精灵等级
    ,b_sprites = []           %% 设置的精灵[{pos, bid}...]

    ,a_face_update_time = 0 %% 自定义头像更新时间
    ,a_face_file = <<>>     %% 自定义头像
    ,b_face_update_time = 0 %% 自定义头像更新时间
    ,b_face_file = <<>>     %% 自定义头像

%%    ,a_hallows_id = 0       %% a方神器id
%%    ,a_hallows_lev = 0       %% a方神器等级
%%    ,a_hallows_skill_lev = 0       %% a方神器技能等级
%%    ,a_hallows_look_id = 0       %% a方神器幻化
%%    ,b_hallows_id = 0       %% b方神器id
%%    ,b_hallows_lev = 0       %% b方神器等级
%%    ,b_hallows_skill_lev = 0       %% b方神器技能等级
%%    ,b_hallows_look_id = 0       %% b方神器幻化
}).

%% 玩家上一期冠军赛信息
-record(champion_result, {
     id = {0, <<>>}         %% 玩家ID
     ,rank = 0              %% 排名
     ,cnum = 0              %% 比赛场数
     ,win = 0               %% 胜利场数
}).
