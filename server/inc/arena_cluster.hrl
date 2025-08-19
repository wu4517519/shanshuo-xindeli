%%----------------------------------------------------
%  跨服竞技场
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(m_arena_cluster_ver, 1).

-define(arena_cluster_match_num, 3).  %% 竞技场抽取对手数
-define(arena_cluster_turn_card, 3).  %% 竞技场翻牌数量

-define(turn_card_status_none, 0).   %% 未打开
-define(turn_card_status_open, 1).   %% 可购买
-define(turn_card_status_reward, 2). %% 已购买

-define(arena_cluster_formation_type_atk, 1). %% 进攻阵容
-define(arena_cluster_formation_type_def, 2). %% 防守阵容

-define(arena_cluster_f_order_hallow_refine, 1). %% 神器精炼等级

-define(arena_cluster_f_ext_face, 1).    %% 自定头像信息
-define(arena_cluster_f_ext_break_groups, 2).    %% 公会突破技能信息

-define(arena_cluster_role_ext_face, 1).    %% 自定头像信息


%% 角色天梯赛信息
-record(m_arena_cluster,{
    ver = ?m_arena_cluster_ver
    ,ref_time = 0            %% 下次可刷新时间
    ,formations = []         %% 防守阵容[{阵容类型，[{队伍序号， 阵法类型， #formation_pos{}，使用的圣器id, 是否隐藏}]}]
    ,ref_list = []           %% 刷新列表
    ,season_ref_time = 0     %% 赛季刷新时间
    ,season_combat_num = 0   %% 本赛季已挑战次数
    ,best_rank = 0           %% 历史最佳排名
    ,day_combat_num = 0      %% 每日挑战次数
    ,acc_combat_num = 0      %% 历史挑战次数
    ,day_reward = []         %% 每日宝箱奖励
    ,turn_card_reward = []   %% 翻牌
    ,turn_card_num = 0       %% 翻牌总次数
    ,turn_card_history = []  %% 翻牌历史记录
    ,worship = 0             %% 点赞次数
    ,worship_list = []       %% 已点赞人数
}).

%% @doc 敌方列表信息
-record(arena_cluster_f, {
    id = {0, <<>>}      %% 角色ID
    ,name = <<>>        %% 角色名
    ,gname = <<>>       %% 联盟名
    ,idx = 0            %% 编号
    ,lev = 0            %% 等级
    ,vip_lev = 0        %% VIP等级
    ,sex = 0            %% 性别
    ,face = 0           %% 头像
    ,power = 0          %% 战力
    ,rank = 0           %% 当前排名
    ,order_info = []      %% 对方布阵方案 #arena_cluster_defense
    ,robot_id = 0       %% 机器人ID >0：为机器人
    ,avatar_id = 0      %% 头像框
    ,look = 0           %% 设置形象
    ,ext = []           %% 角色额外数据
}).

%% @doc 对手布阵数据
-record(arena_cluster_f_order, {
    order,                    %% 队伍id
    formation_type = 1,       %% 阵法
    hallows_id = 0,           %% 神器id
    hallows_lev = 0,          %% 神器等级
    hallows_skill_lev = 0,    %% 神器技能等级
    pos_info = [],            %% 阵法[#arena_cluster_f_pos{}]

    hallows_look_id = 0,      %% 神器幻化
    hallows_lucky = 0,        %% 神器幸运值
    hallows_seal = 0,         %% 神器圣印数量
    hallows_all_look_ids = [],   %% 神器所有拥有的幻化皮肤
    power = 0,                %% 阵容总战力
    is_hidden = 0,            %% 是否被隐藏
    extra = []                %% 阵容额外参数
}).

%% 伙伴信息
-record(arena_cluster_f_pos, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,use_skin = 0       %% 使用皮肤

    ,dower_skill = []   %% 天赋技能
    ,set_skill = []     %% 天赋技能

    ,attr               %% 属性
    ,extra = []         %% 额外参数
}).

%% 竞技排行信息
-record(arena_cluster_rank, {
    rank = 0               %% 排名
    ,id = {0, <<>>}        %% 角色ID
    ,score = 0             %%  积分
}).

%% 竞技角色信息
-record(arena_cluster_role, {
    id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,vip = 0                    %%  VIP等级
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
    ,cont_win = 0               %%  连胜次数
    ,ext = []                   %%  额外数据
}).

%% 玩家日志信息
-record(role_arena_cluster_log, {
    id = {0, <<>>}            %% 角色id
    ,list = []                %% 日志信息
}).

%% 具体日志信息
-record(arena_cluster_log, {
    id = 0                    %%  日志ID
    ,atk_id = {0, <<>>}       %%  进攻方ID
    ,atk_name = <<>>          %%  进攻方名字
    ,atk_face = 0             %%  进攻方头像
    ,atk_lev = 0              %%  进攻方等级
    ,atk_rank = 0             %%  进攻方排名
    ,atk_score = 0        %%  进攻方段位

    ,def_id = {0, <<>>}       %%  防守方ID
    ,def_name = <<>>          %%  防守方名字
    ,def_face = 0             %%  防守方头像
    ,def_lev = 0              %%  防守方等级
    ,def_rank = 0             %%  防守方排名
    ,def_score = 0        %%  防守方段位

    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,win_count = 0            %%  胜利次数
    ,lose_count = 0            %%  失败次数
    ,combat_type = 0          %% 战斗类型

    ,replay_list = []         %%  录像列表 [{round, #arena_cluster_replay{}}]
    ,time = 0                 %%  时间
    ,atk_face_update_time = 0   %% 头像更新时间
    ,atk_face_file = <<>>       %% 头像文件
    ,def_face_update_time = 0   %% 头像更新时间
    ,def_face_file = <<>>       %% 头像文件
}).

%% 录像基础数据信息
-record(arena_cluster_replay, {
    id = 0                  %% 录像ID

    ,round = 0              %% 回合数
    ,ret = 0                %% 结果(0:平 1:A胜 2:B胜)
    ,time = 0               %% 时间

    ,a_id = {0, <<>>}      %% A方信息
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
-record(arena_cluster_replay_partner, {
    pos = 0         %% 位置
    ,bid = 0         %% BID
    ,lev = 0         %% 等级
    ,star = 0        %% 星级
    ,ext = []               %% 附加参数
}).

%% 挑战锁住
-record(arena_cluster_fight_lock, {
    id = {0, <<>>}          %% 角色ID
    ,is_fight = 0           %% 是否正在被挑战
    ,fight_rid = {0, <<>>}  %% 正在被角色挑战
    ,fight_pid = 0          %% 战斗PID(多场战斗的PID)
}).
