%%----------------------------------------------------
%  组队竞技场
%% @author lfl 240039421@qq.com
%%----------------------------------------------------

-define(M_ARENA_TEAM_VER, 4).  %% 组队竞技场版本号
-define(arena_team_ver, 1).    %% 队伍数据版本号
-define(c_arena_team_ver, 1).    %% 匹配池队伍数据版本号

%% 常量
-define(arena_team_max_num, 3).  %% 队伍最大人数
-define(arena_team_open_lev, arena_team_data:get_const(open_lev)).  %% 队伍最大人数

-define(arena_team_event_type_1, 1).  %% 加入新队伍
-define(arena_team_event_type_2, 2).  %% 队伍信息变更
-define(arena_team_event_type_3, 3).  %% 新的入队申请
-define(arena_team_event_type_4, 4).  %% 新的入队邀请
-define(arena_team_event_type_5, 5).  %% 被踢出队伍
-define(arena_team_event_type_6, 6).  %% 战斗结算

-define(arena_team_award_state_none, 0).  %% 未达成
-define(arena_team_award_state_award, 1).  %% 可领取
-define(arena_team_award_state_finish, 2).  %% 已领取

-define(arena_team_ext_date_1, 1).      %% 额外参数:是否队长
-define(arena_team_ext_date_2, 2).      %% 额外参数:加入队伍时间戳
-define(arena_team_ext_date_3, 3).      %% 额外参数:hallows_lev
-define(arena_team_ext_date_4, 4).      %% 额外参数:hallows_skill_lev
-define(arena_team_ext_date_5, 5).      %% 额外参数:hallows_look_id
-define(arena_team_ext_date_6, 6).      %% 是否在线

-define(c_arena_team_ext_date_1, 1).      %% 额外参数:最后一场是否胜利

-define(arena_base_score, 1000).      %% 组队竞技场基础分

%% 角色组队竞技场信息
-record(m_arena_team, {
    ver = ?M_ARENA_TEAM_VER
    ,period = 0             %% 周期
    ,team_id = {0, <<>>}    %% 队伍id

    ,combat_count = 0       %% 已挑战次数
    ,award_list = []        %% 奖励 [{id, 状态}]

    ,old_data = []          %% 上期数据

    ,point_info = []        %% {}
}).

%% 队伍信息
-record(arena_team, {
    ver = ?arena_team_ver       %% 版本号
    ,id = {0, <<>>}             %% 队伍id
    ,creat_id = {0, <<>>}       %% 创建者id
    ,leader_id = {0, <<>>}      %% 队长id
    ,leader_name = <<>>         %% 队长名

    ,team_pid = 0               %% 队伍pid
    ,team_name = <<>>           %% 队伍名
    ,team_limit_power = 0       %% 入队战力限制
    ,team_limit_lev = 0         %% 入队等级限制
    ,team_is_check = 0          %% 入队是否需要审核

    ,team_power = 0             %% 队伍战力
    ,team_match_power = 0       %% 队伍历史最大战力

    ,team_members = []          %% 队员详情

    ,join_list = []             %% 申请加入列表
    ,is_sign = 0                %% 是否报名

    ,join_num = 1               %% 队伍人数(加个索引，用于ets selete)

    ,rival_info = []            %% 对手数据
    ,count = 0                  %% 剩余挑战次数
    ,add_time = 0               %% 下次回复次数时间
    ,combat_count = 0           %% 已挑战次数
}).

%% 匹配池数据
-record(c_arena_team, {
    ver = ?c_arena_team_ver       %% 版本号
    ,id = {0, <<>>}             %% 队伍id

    ,rank = 0                    %% 排名
    ,score = 1000                  %% 积分
    ,team_match_power = 0       %% 队伍历史最大战力
    ,score_time = 0             %% 达到积分的时间

    ,ext = []                   %% 额外数据

    ,members = []               %% 成员列表
}).

%% 队伍成员信息
-record(arena_team_member, {
    id = {0, <<>>}              %% 成员id
    ,name = <<>>                %% 成员名
    ,lev = 0                    %% 成员等级
    ,face_id = 0                %% 成员等级
    ,avatar_bid = 0             %% 头像框
    ,power = 0                  %% 成员战力
    ,pos = 0                    %% 位置
    ,is_hide = 0                %% 是否设置阵容隐藏
    ,team_partner = []          %% 伙伴布阵信息[#arena_team_partner{}]

    ,formation_type = 1         %% 使用的阵法
    ,hallows_id = 0             %% 使用的圣器
    ,sprite_lev = 0             %% 精灵等级
    ,sprites = []               %% 精灵布阵

    ,ext = []                   %% 额外数据

    ,face_update_time = 0       %% 自定义头像更新时间
    ,face_file = <<>>           %% 自定义头像
    ,break_groups = []          %%公会突破技能
}).

%% 队员伙伴数据(用于显示，战斗数据实时取阵容数据)
-record(arena_team_partner, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,skin_id = 0        %% 皮肤id

    ,ext = []           %% 额外数据
}).

%% 对手数据(用于显示，战斗数据实时取阵容数据)
-record(arena_team_rival, {
    id = {0, <<>>}              %% 队伍id
    ,leader_id = {0, <<>>}      %% 队长id
    ,team_name = <<>>           %% 队伍名
    ,team_power = 0             %% 队伍战力
    ,team_rank = 0              %% 队伍排名
    ,team_score = 0             %% 队伍积分
    ,team_members = []          %% 队员详情

    ,defense = []            %% 队伍战斗数据(在匹配到的瞬间就固定住) [{order, FormationType, }]

    ,ext = []           %% 额外数据
}).

%% 对手防守数据(用于显示，战斗数据实时取阵容数据)
-record(arena_team_defense, {
    order,              %% 队伍id
    role_id,           %% 角色id
    role_lev,           %% 角色等级
    formation_type,     %% 阵法
    hallows_id,         %% 神器id
    hallows_lev,        %% 神器等级
    hallows_skill_lev,  %% 神器技能等级
    partner_infos,       %% 阵法[#arena_term_partners_info{}]

    hallows_look_id,     %% 神器幻化
    hallows_lucky,       %% 神器幸运值
    hallows_seal,       %% 神器圣印数量
    hallows_refine,       %% 神器精炼
    hallows_all_look_ids = [],   %% 神器所有拥有的幻化皮肤
    sprite_lev = 0,   %% 精灵等级
    sprites = [],       %% 精灵布阵
    sprites_attr,       %% 精灵布阵
    extra = [],          %% 额外参数
    break_groups = []      %%公会突破技能

}).

%% 伙伴战斗信息
-record(arena_term_partners_info, {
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
    ,extra = []         %% 额外参数
}).

%% 日志信息
-record(role_arena_team_log, {
    id = {0, <<>>}            %% 队伍id
    ,list = []                %% 日志信息
}).

%% 具体日志信息
-record(arena_team_log, {
    id = 0                    %%  日志ID

    ,atk_id = {0, <<>>}  %%  进攻方队伍ID
    ,atk_name = <<>>     %%  进攻方名字
    ,a_score = 0            %% 自己战斗前积分
    ,a_new_score = 0            %% 自己战斗后积分
    ,a_rank = 0            %% 自己战斗前排名
    ,a_new_rank = 0            %% 自己战斗后排名
    ,a_team_members = []           %% 自己队伍详情
    ,a_team_power = 0           %% 自己队伍战力

    ,b_team_id = {0, <<>>}   %% 对方队伍id
    ,b_score = 0      %% 对方战斗前积分
    ,b_new_score = 0          %% 对方战斗后积分
    ,b_rank = 0        %% 对方战斗前排名
    ,b_new_rank = 0        %% 对方战斗后排名
    ,b_team_name = <<>>        %% 对方队伍名
    ,b_team_members = []        %% 对方队员详情
    ,b_team_power = 0           %% 对方战力

    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,win_count = 0            %%  胜利次数
    ,lose_count = 0            %%  失败次数

    ,replay_list = []         %%  录像列表 [{round, #arena_team_replay_info{}}]
    ,time = 0                 %%  时间
}).

%% 录像基础数据信息
-record(arena_team_replay_info, {
    id = 0                  %% 录像ID

    ,round = 0              %% 回合数
    ,ret = 0                %% 结果(0:平 1:A胜 2:B胜)
    ,time = 0               %% 时间

    ,a_id = {0, <<>>}      %% A方id
    ,a_power = 0            %% A方战力
    ,a_formation_type = 0   %% A方阵法类型
    ,a_order = 0            %% A队伍编号
    ,a_end_hp = 0           %% A队伍剩余血量百分比

    ,b_id = {0, <<>>}      %% B方信息
    ,b_power = 0            %% B方战力
    ,b_formation_type = 0   %% B方阵法类型
    ,b_order = 0            %% B队伍编号
    ,b_end_hp = 0           %% B队伍剩余血量百分比

    ,a_plist = []           %% A方伙伴
    ,b_plist = []           %% B方伙伴

    ,ext = []               %% 附加参数
}).

%% 录像伙伴数据信息
-record(arena_team_replay_partner, {
    pos = 0         %% 位置
    ,bid = 0         %% BID
    ,lev = 0         %% 等级
    ,star = 0        %% 星级
    ,skin_id = 0     %% 皮肤id
    ,ext = []               %% 附加参数
}).

%% 战斗结算参数
-record(arena_team_arge, {
    result = 0             %% 战斗结果
    ,win_count = 0         %% 胜利次数
    ,lose_count = 0        %% 失败次数

    ,a_team_id = {0, <<>>}  %% 自己队伍id
    ,a_score = 0            %% 自己战斗前积分
    ,a_new_score = 0            %% 自己战斗后积分
    ,a_rank = 0            %% 自己战斗前排名
    ,a_new_rank = 0            %% 自己战斗后排名
    ,a_team_members = []           %% 自己队员详情
    ,a_team_name = 0           %% 自己队伍名

    ,b_team_id = {0, <<>>}   %% 对方队伍id
    ,b_score = 0      %% 对方战斗前积分
    ,b_new_score = 0          %% 对方战斗后积分
    ,b_rank = 0        %% 对方战斗前排名
    ,b_new_rank = 0        %% 对方战斗后排名
    ,b_team_name = 0        %% 对方队伍名
    ,b_team_members = []        %% 对方队员详情

    ,all_hurt_statistics = []   %% 伤害统计

    ,extra = []         %% 额外参数
}).