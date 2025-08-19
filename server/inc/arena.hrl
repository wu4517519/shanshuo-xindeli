%%----------------------------------------------------
% 竞技场
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(M_ARENA_VER, 1).     %% 版本号

-define(arena_daily_reward_time, arena_data:get_const(daily_reward_time)).
-define(arena_match_num, 3).  %% 竞技场抽取对手数

%% 角色竞技场信息
-record(m_arena, {
    ver = ?M_ARENA_VER
    ,ref_time = 0       %% 下次可刷新时间
    ,ref_list = []      %% 挑战对方信息 #arena_f{}
    ,cont_win = 0       %% 连胜次数
    ,buff_id = 0        %% BUFFID
    , season_ref_time = 0        %% 赛季奖励刷新时间
    ,can_combat_num = 0 %% 今天可挑战次数
    ,had_combat_num = 0 %% 本赛季已挑战次数
    ,buy_combat_num = 0 %% 今天已购买挑战次数
    ,acc_combat_num = 0 %% 历史累计挑战次数
    , season_reward = []    %% 赛季挑战奖励信息
}).

%% @doc 敌方列表信息
-record(arena_f, {
    id = {0, <<>>}      %% 角色ID
    ,name = <<>>        %% 角色名
    ,idx = 0            %% 编号
    ,lev = 0            %% 等级
    ,sex = 0            %% 性别
    ,face = 0           %% 头像
    ,power = 0          %% 战力
    ,status = 0         %% 状态(0:可挑战 1:已挑战)
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 圣器ID
    ,pos_info = []      %% 对方上阵伙伴 
    ,robot_id = 0       %% 机器人ID >0：为机器人
    ,avatar_id = 0      %%  头像框
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
    ,gid = {0, <<>>}      %% 公会id
    ,gname = <<>>         %% 公会名称
}).

%% 敌方伙伴信息
-record(arena_f_pos, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,quality = 0        %% 品质
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,speed = 0          %% 速度
    ,atk = 0            %% 攻击
    ,def = 0            %% 防御
    ,hp = 0             %% 气血
    ,attr_ratio = 1000  %% 属性比例
    ,ext                %% 伙伴情况 #partner{}
}).

%% 竞技角色信息
-record(arena_role, {
    id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,lev = 0                    %%  等级 
    ,sex = 0                    %%  性别
    ,gid = {0, <<>>}            %%  联盟ID
    ,gname = <<>>               %%  联盟名称
    ,face = 0                   %%  头像
    ,power = 0                  %%  战力
    ,max_power = 0              %%  最大战力
    ,lookid = 0                 %%  形象ID
    ,score = 0                  %%  积分
    ,rank = 0                   %%  排名
    ,time = 0                   %%  上一次挑战时间
    ,avatar_id = 0              %%  头像框
    ,champion_power = 0         %%  冠军赛战力
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 竞技排行信息
-record(arena_rank, {
     rank = 0               %% 排名
     ,id = {0, <<>>}        %% 角色ID
     ,score = 0             %%  积分
}).

%% 角色日志
-record(arena_role_log, {
    id = {0, <<>>}          %% 角色ID
    ,logs = []              %% 日志列表
}).

%% 具体日志信息
-record(arena_pk_log, {
    id = 0                    %%  日志ID
    ,rid = {0, <<>>}          %%  对方角色ID
    ,name = <<>>              %%  对方名称
    ,lev = 0                  %%  对方等级 
    ,sex = 0                  %%  对方性别
    ,face = 0                 %%  对方头像
    ,avatar_id = 0            %%  对方头像框
    ,power = 0                %%  对方战力
    ,type = 1                 %%  类型 1:进攻 2:防守
    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,replay_id = 0            %%  录像ID
    ,score = 0                %%  变化积分
    ,time = 0                 %%  时间
    ,face_update_time = 0     %% 自定义头像更新时间
    ,face_file = <<>>         %% 自定义头像
}).
