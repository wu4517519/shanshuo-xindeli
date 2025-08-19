%%----------------------------------------------------
%  组队竞技场
%% @author lfl 240039421@qq.com
%%----------------------------------------------------

-define(m_holiday_arena_team_ver, 3).  %% 组队竞技场版本号
-define(holiday_arena_team_role_ver, 1).  %% 组队竞技场版本号
-define(c_holiday_arena_match_ver, 1).  %% 组队竞技场版本号

%% 匹配池数据
-record(m_holiday_arena_team, {
    ver = ?m_holiday_arena_team_ver       %% 版本号
    ,period = 0                 %% 赛季周期
    ,award_lists = []           %% 段位奖励领取状态
    ,old_data = []              %% 历史数据

    ,ref_count = 0              %% 刷新对手次数
    ,atk_defens = []            %% 进攻方数据
    ,def_defens = []            %% 防守方数据
    ,end_time = 0               %% 对手结束时间戳
    ,is_enter = 0               %% 当前对手是否已确认

    ,is_mail = 0                %% 是否有补发段位等级奖励
}).

%% 排名
-record(holiday_arena_team_rank, {
    rank = 0                    %% 排名
    ,score = 1000               %% 积分
    ,score_lev = 1              %% 段位
    ,id = {0, <<>>}             %% 角色id
    ,score_time = 0             %% 上榜时间
    ,power = 0                  %% 战力
}).

%% 队友关系
-record(holiday_arena_team_team, {
    id = {0, <<>>}              %% 角色id
    ,team_role_id = {0, <<>>}   %% 队友id
    ,is_leader = 0              %% 是否队长
    ,pos = 0                    %% 位置
    ,is_lock = 0                %% 是否锁定
    ,match_time = 0             %% 匹配对手有效期
}).

%% 队伍成员信息(存放在本地服和队友服)
-record(holiday_arena_team_role, {
    ver = ?holiday_arena_team_role_ver       %% 版本号
    ,id = {0, <<>>}              %% 成员id
    ,name = <<>>                %% 成员名
    ,lev = 0                    %% 成员等级
    ,face_id = 0                %% 成员等级
    ,avatar_bid = 0             %% 头像框
    ,power = 0                  %% 成员历史最高战力
    ,team_power =0              %% 组队竞技场阵容战力
    ,face_update_time = 0       %% 自定义头像更新时间
    ,face_file = <<>>           %% 自定义头像
    ,is_online =0               %% 是否在线

    ,rank = 0                   %% 排名
    ,score = 1000               %% 积分
    ,score_lev = 1              %% 段位
    ,score_time = 0             %% 达到积分的时间

    ,ext = []                   %% 额外数据
}).

%% 队伍成员客户端数据结构
-record(holiday_arena_team_member, {
    id = {0, <<>>}              %% 成员id
    ,name = <<>>                %% 成员名
    ,face_id = 0                %% 头像
    ,power = 0                  %% 战力
    ,avatar_bid = 0             %% 头像框
    ,lev = 0                    %% 等级
    ,pos = 1                    %% 位置
    ,is_leader = 1              %% 是否队长
    ,rank = 0                   %% 排名
    ,score = 0                  %% 积分
    ,score_lev = 0              %% 段位
    ,face_update_time = 0       %% 自定义头像更新时间
    ,face_file = <<>>           %% 自定义头像
    ,is_online =0               %% 是否在线
    ,ext = []                   %% 额外数据
}).

%% 队伍成员战斗结构
-record(holiday_arena_team_defense_role, {
    id = {0, <<>>}              %% 成员id
    ,name = <<>>                %% 成员名
    ,face_id = 0                %% 头像
    ,power = 0                  %% 战力
    ,avatar_bid = 0             %% 头像框
    ,lev = 0                    %% 等级
    ,pos = 1                    %% 位置
    ,is_leader = 1              %% 是否队长
    ,rank = 0                   %% 排名
    ,score = 0                  %% 积分
    ,score_lev = 0              %% 段位
    ,face_update_time = 0       %% 自定义头像更新时间
    ,face_file = <<>>           %% 自定义头像

    ,formation_type = 0             %% 阵法
    ,hallows_id = 0                 %% 神器id
    ,hallows_lev = 0                %% 神器等级
    ,hallows_skill_lev = 0          %% 神器技能等级
    ,partner_infos = []              %% 阵法[#holiday_arena_team_partners_info{}]
    ,hallows_look_id = 0            %% 神器幻化
    ,hallows_lucky = 0              %% 神器幸运值
    ,hallows_seal = 0               %% 神器圣印数量
    ,hallows_all_look_ids = []   %% 神器所有拥有的幻化皮肤
    ,hallows_refine = 0         %% 神器精炼等级

    ,sprite_lev =  0            %% 精炼等级
    ,sprite_breka_lev =  0      %% 精炼突破等级
    ,sprite_attr                %% 精灵属性
    ,sprites = []               %% 精灵

    ,ext = []                   %% 额外数据
    ,break_groups = []          %%公会突破技能
}).

%% 伙伴信息
-record(holiday_arena_team_partners_info, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,use_skin = 0       %% 使用的皮肤
    ,resonate_lev = 0    %% 共鸣前的等级

    ,dower_skill = []   %% 天赋技能
    ,set_skill = []     %% 天赋技能

    ,attr               %% 属性
    ,extra = []         %% 额外参数
}).

%% 玩家日志信息
-record(role_holiday_arena_team_log, {
    id = {0, <<>>}            %% 角色id
    ,list = []                %% 日志信息 [#holiday_arena_team_log{}]
}).

%% 具体日志信息
-record(holiday_arena_team_log, {
    id = 0                    %%  日志ID
    ,is_atk = 0               %%  是否进攻方
    ,atk_id = {0, <<>>}       %%  进攻方ID
    ,atk_name = <<>>          %%  进攻方名字
    ,atk_power = <<>>         %%  进攻方总战力
    ,atk_face = []            %%  进攻方头像[{pos, face_id, lev, avatar_bid, face_file, face_update_time}]

    ,atk_ole_rank = 0         %%  进攻方战斗前排名
    ,atk_rank = 0             %%  进攻方战斗后排名
    ,atk_ole_score = 0        %%  进攻方战斗前积分
    ,atk_score = 0            %%  进攻方战斗后积分

    ,def_id = {0, <<>>}       %%  防守方ID
    ,def_name = <<>>          %%  防守方名字
    ,def_power = <<>>         %%  防守方总战力
    ,def_face = []             %%  防守方头像[{pos, face_id, lev, avatar_bid}]

    ,def_ole_rank = 0         %%  进攻方战斗前排名
    ,def_rank = 0             %%  进攻方战斗后排名
    ,def_ole_score = 0        %%  进攻方战斗前积分
    ,def_score = 0            %%  进攻方战斗后积分

    ,ret = 1                  %%  进攻结果 1:胜利 2:失败
    ,win_count = 0            %%  胜利次数
    ,lose_count = 0           %%  失败次数

    ,replay_list = []         %%  录像列表 [{round, #holiday_arena_team_log_info{}}]
    ,time = 0                 %%  时间
}).

-record(holiday_arena_team_log_face, {
    id = {0, <<>>}          %% 角色id
    ,pos = 1                %% 站位
    ,is_leader = 1          %% 是否队长
    ,lev = 1                %% 等级
    ,name = <<>>            %% 名字
    ,face_id = 0            %% 头像id
    ,avatar_bid = 0         %% 头像框
    ,face_file = <<>>          %% 自定义头像
    ,face_update_time = 0   %% 自定义头像时间
}).

%% 录像基础数据信息
-record(holiday_arena_team_log_info, {
    id = 0                  %% 录像ID
    ,round = 0              %% 回合数
    ,ret = 0                %% 结果(0:平 1:A胜 2:B胜)
    ,time = 0               %% 时间

    ,a_id = {0, <<>>}       %% A方信息
    ,a_name = <<>>          %% A方名字
    ,a_power = 0            %% A方战力
    ,a_formation_type = 0   %% A方阵法类型
    ,a_order = 0            %% A队伍编号
    ,a_end_hp = 0           %% A队伍剩余血量百分比
    ,a_hallows_id = 1       %% 神器id
    ,a_hallows_look_id = 0  %% 神器幻化id
    ,a_sprite_lev = 0       %%  精灵等级
    ,a_sprites = []         %%  精灵布阵

    ,b_id = {0, <<>>}       %% B方信息
    ,b_name = <<>>          %% B方名字
    ,b_power = 0            %% B方战力
    ,b_formation_type = 0   %% B方阵法类型
    ,b_order = 0            %% B队伍编号
    ,b_end_hp = 0           %% B队伍剩余血量百分比
    ,b_hallows_id = 1       %% 神器id
    ,b_hallows_look_id = 0  %% 神器幻化id
    ,b_sprite_lev = 0       %%  精灵等级
    ,b_sprites = []         %%  精灵布阵

    ,a_plist = []           %% A方伙伴 [#holiday_arena_team_log_partner{}]
    ,b_plist = []           %% B方伙伴 [#holiday_arena_team_log_partner{}]

    ,ext = []               %% 附加参数
}).

%% 录像伙伴数据信息
-record(holiday_arena_team_log_partner, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,power = 0          %% 战力
    ,skin_id = 0        %% 皮肤id
    ,resonate_lev = 0   %% 共鸣前的等级

    ,hurt = 0           %% 伤害量
    ,be_hurt = 0        %% 抗伤
    ,curt = 0           %% 治疗

    ,ext = #{}          %% 额外参数
}).