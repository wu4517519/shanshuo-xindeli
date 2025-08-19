%%----------------------------------------------------
% 巅峰冠军赛
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------

%% 常量
-define(m_arena_peak_champion_var, 2).

-define(arena_peak_champion_check_time, 10*60).       %% 等待数据上传所需时间(等待10分钟)
-define(arena_peak_champion_ready_time, 10*60).       %% 准备竞猜数据所需时间(等待10分钟)

-define(peak_champion_32_pk_ext_face_file, 1).       %% 自定义头像

%% @doc 巅峰冠军赛个人数据
-record(m_arena_peak_champion, {
    var = ?m_arena_peak_champion_var
    ,period = 0                                       %% 当前赛季周期
    ,zone_id = 0                                      %% 当前赛季战区 (用于存放红点刷新)
    ,old_periods = []                                 %% 旧数据 （用于存放红点数据）
    ,defense = []                                     %% 阵容数据
}).

%% @doc 巅峰冠军赛赛区战况
-record(c_arena_zone_info, {
    zone_id = 0             %% 战区id
    ,main_id = <<>>         %% 主服id
    ,main_list = []         %% 由哪些主服组成的
    ,srv_lists = []         %% 赛区内所有服
    ,do_merge_lists = []    %% 赛区内被合掉的服 (因为周期跨度太长，执行合服次数过多，所以保存一份,用于计算新主服)
    ,num = 0                %% 赛区人数
}).

%% @doc 巅峰冠军赛赛区战区排名状况
-record(arena_peak_rank_info, {
    zone_id = {0, 0}    %% {战区id, 周期}
    ,list = 0           %% 排名信息
}).

%% @doc 巅峰冠军赛排名信息
-record(arena_peak_rank, {
    rank = 0            %% 排名
    ,id = {0, <<>>}     %% 角色id
    ,name = 0           %% 角色名
    ,lev = 0            %% 等级
    ,face_id = 0        %% 头像
    ,avatar_bid = 0     %% 头像框
    ,score = 0          %% 积分
    ,power = 0          %% 战力
    ,sex = 0            %% 性别

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% @doc 巅峰冠军赛参与成员信息
-record(arena_peak_champion_role, {
    id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,lev = 0                    %%  等级
    ,face_id = 0                %%  头像
    ,avatar_bid = 0             %%  头像框
    ,sex = 0                    %%  性别

    ,power = 0                  %%  3队总战力
    ,defense = []               %%  防守阵容
    ,sprite_lev = 0             %%  精灵等级
    ,sprites = []               %%  精灵布阵
    ,sprites_attr               %%  精灵属性

    ,old_rank = 0               %%  原循环赛排名
    ,old_score = 0              %%  原循环赛积分
    ,score = 0                  %%  (选拔赛)积分
    ,score_32 = 0               %%  (32强)积分
    ,rank = 0                   %%  排名
    ,robot_id = 0               %%  机器人ID
    ,group = 0                  %%  组号
    ,group256 = 0               %%  晋级赛组号
    ,group64 = 0                %%  冠军赛组号
    ,combat_num = 0             %%  累计参战次数
    ,win = 0                    %%  胜利次数
    ,lose = 0                   %%  失败次数

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
    ,sprites_list = []    %%设置的精灵[{team, [{pos, bid}]}]
    ,break_groups = []      %%公会突破技能

}).

%% @doc 巅峰冠军赛参与成员信息
-record(arena_peak_role_defense, {
    order = 0                   %%  队伍序号
    ,formation_type = 1         %%  阵法类型
    ,hallows_id = 1                %% 神器id
    ,hallows_lev = 0                %% 神器id
    ,hallows_look_id = 0          %% 神器等级
    ,hallows_skill_lev = 0           %% 神器技能等级
    ,hallows_lucky = 0           %% 神器幸运值
    ,hallows_seal = 0           %% 神器圣印数量
    ,hallows_refine = 0           %% 神器精炼
    ,hallows_all_look_ids = []   %% 神器所有拥有的幻化皮肤

    ,power = 0                     %% 战力
    ,plist = []                 %%  伙伴信息
}).

%% 伙伴信息
-record(arena_peak_role_partner, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,skin_id = 0        %% 皮肤id

    ,dower_skill = []   %% 天赋技能
    ,set_skill = []     %% 天赋技能
    ,attr               %% 属性

    ,hurt = 0           %% 伤害量
    ,behurt = 0         %% 抗伤
    ,curt = 0           %% 治疗
    ,ext = #{}          %% 额外参数
}).

%% 结果信息
-record(arena_peak_result_info, {
    order = 0            %% 第几回合
    ,ret = 0             %% "1:A胜 2:B胜"
    ,time = 0            %% 战斗时间
    ,round = 0           %% 战斗回合总数
    ,a_end_hp = 0        %% A队伍剩余血量百分比
    ,b_end_hp = 0        %% B队伍剩余血量百分比
    ,replay_info = {0, <<>>}   %% 录像id
}).

%% 32强 比赛信息
-record(peak_champion_32_pk, {
    pos = 0            %% 位置
    ,id = {0, <<>>}    %% 角色ID
    ,name = <<>>       %% 角色名
    ,lev = 0           %% 等级
    ,face_id = 0       %% 头像
    ,avatar_bid = 0    %%  头像框
    ,sex = 0           %% 性别
    ,max_power = 0     %% 最高战力
    ,ret = 0           %% 结果(0:未开始 1:胜利 2:失败)
    ,ext = []          %% 额外数据 {?peak_champion_32_pk_ext_xxx, int, str}
}).

%% 巅峰冠军赛竞猜战斗信息
-record(peak_champion_pk, {
    id = 0                  %% 唯一ID
    ,step = 0               %% 阶段
    ,round = 0              %% 回合
    ,group = 0              %% 小组
    ,score = 0              %% 获取积分
    ,is_guess = 1           %% 参与竞猜
    ,a_pos = 0              %% A位置
    ,a_id = {0, <<>>}       %% A方ID
    ,a_name = <<>>          %% A方名称
    ,a_lev = 0              %% A方等级
    ,a_face = 0             %% A方头像
    ,a_avatar_id = 0        %% A方头像框
    ,a_sex = 0              %% A方性别
    ,a_defense = []         %% A方伙伴信息
    ,a_bet = 0              %% A方获得押注
    ,a_power = 0            %% A方战力
    ,a_robot_id = 0         %% A方机器人ID

    ,b_pos = 0              %% B位置
    ,b_id = {0, <<>>}       %% B方ID
    ,b_name = <<>>          %% B方名称
    ,b_lev = 0              %% B方等级
    ,b_face = 0             %% B方头像
    ,b_avatar_id = 0        %% B方头像框
    ,b_sex = 0              %% B方性别
    ,b_defense = []         %% B方伙伴信息
    ,b_bet = 0              %% B方获得押注
    ,b_power = 0            %% B方战力
    ,b_robot_id = 0         %% B方机器人ID

    ,ret = 0                %% 结果(0:未打 1:A胜 2:B胜)
    ,result_info = []       %% 结果信息 [#arena_peak_result_info{}]
    ,diff_power = 0         %% 战力差
    ,pk_rlist = []          %% 累计挑战列表

    ,a_sprite_lev = 0         %% 精灵等级
    ,a_sprites = []           %% 设置的精灵[{pos, bid}...]
    ,a_sprite_attr            %% 精灵属性
    ,b_sprite_lev = 0         %% 精灵等级
    ,b_sprites = []           %% 设置的精灵[{pos, bid}...]
    ,b_sprite_attr            %% 精灵属性

    ,a_face_update_time = 0 %% 自定义头像更新时间
    ,a_face_file = <<>>     %% 自定义头像
    ,b_face_update_time = 0 %% 自定义头像更新时间
    ,b_face_file = <<>>     %% 自定义头像

    ,a_sprites_list = []    %%设置的精灵[{team, [{pos, bid}]}]
    ,b_sprites_list = []    %%设置的精灵[{team, [{pos, bid}]}]
    ,a_break_groups = []    %%a方公会突破技能
    ,b_break_groups = []    %%b方公会突破技能
}).
