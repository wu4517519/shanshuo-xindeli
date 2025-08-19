%%----------------------------------------------------
% 竞技场
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(M_ARENA_ELITE_VER, 6).     %% 版本号
-define(arena_arena_elite_rank_ver, 2).  %% 排行数据版本号
-define(arena_arena_elite_role_ver, 4).  %% 匹配角色数据版本号
-define(c_arena_arena_elite_role_ver, 4).  %% 匹配角色数据版本号
-define(arena_arena_elite_log_ver, 2).  %% 匹配角色数据版本号
-define(c_arena_elite_srv_ver, 1).  %% 匹配角色数据版本号

%% 常量
-define(m_arena_elite_defens_normal, 1).       %% 常规赛阵容
-define(m_arena_elite_defens_king, 2).         %% 王者赛阵容
-define(m_arena_elite_max_star, arena_elite_data:get_constant(strength_var4)).           %% 精英赛阵容最大星数

%% 角色精英赛记录拓展数据
-define(arena_elite_extra_data_five_result_nomal, 1).        %% 常规赛最近5场胜负状态
-define(arena_elite_extra_data_five_result_king, 2).         %% 王者赛最近5场胜负状态
-define(arena_elite_extra_data_manifsto, 3).                %% 精英赛宣言数据[{pos, binary}]
-define(arena_elite_extra_data_manifsto2, 4).                %% 精英赛新宣言数据[{pos, binary}]

-define(arena_elite_acc_combat_time_day, 2).       %% 精英赛挑战次数累计天数

%% 附加参数
-define(arena_elite_rival_defense_hallows_refine, 1).        %% 神器精炼等级
-define(arena_elite_rival_defense_sprite_info, 2).           %% 精灵数据

%% 段位赛战令
-define(M_ARENA_ELITE_WAR_ORDER, 2).     %% 段位赛战令版本号

%% 角色精英赛信息
-record(m_arena_elite, {
    ver = ?M_ARENA_ELITE_VER
    ,lev = 1                    %% 段位
    ,init_lev = 1               %% 本赛季初始段位
    ,period = 0                 %% 本赛季周期
    ,score = 0                  %% 积分

    %% 此数据在0点重置
    ,day_combat_count = 0       %% 今天已挑战次数
    ,day_buy_count = 0          %% 今天已购买挑战次数
    ,frist_ref_time = 0         %% 存储连胜次数
    ,ref_count = 0              %% 今日匹配次数
    ,match_cd_time = 0          %% 匹配CD结束时间戳
%%    ,day_acc_cd_time = 0        %% 累计cd减免时间

    ,had_combat_num = 0         %% 本赛季已挑战次数
    ,acc_combat_num = 0         %% 历史累计挑战次数
    ,lev_reward = []            %% 赛季段位奖励信息
    ,last_combat_id = {0, <<>>} %% 上次挑战对手
    ,promoted_info = []         %% 晋级赛信息
    ,rival_info = []            %% 对手信息[{对手刷新时间戳, #arena_elite_role{}}]

    ,defens = []                %% 防守/对战阵容[#m_arena_elite_defens{}, #m_arena_elite_defens{}]

    ,old_rank = []              %% 历史赛季段位/积分 [{周期，{段位，积分}}]

    %% 版本4新增数据
    ,day_point_count = []       %% 今日点赞了谁[{周期，id}]
    ,log = []                   %% 记录信息[#m_arena_elite_log{}]
    ,extra = []                 %% 额外参数

    ,last_reset_time = 0        %% 上次刷新时间
    ,max_day_buy_count = 0      %% 今日可最大购买次数

    ,is_skip = 0                %% 是否跳过战前布阵
}).

%% 竞技角色信息
-record(arena_elite_role_best, {
    id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,lev = 0                    %%  等级
    ,sex = 0                    %%  性别
    ,gid = {0, <<>>}            %%  联盟ID
    ,gname = <<>>               %%  联盟名称
    ,face = 0                   %%  头像
    ,power = []                 %%  战力[{队伍1，战力}，{队伍2，战力}]
    ,look_id = 0                %%  形象ID
    ,score = 0                  %%  积分
    ,elite_lev = 0              %%  段位
    ,time = 0                   %%  挑战时间
    ,avatar_id = 0              %%  头像框
    ,is_king = 0                %%  是否获取王者赛资格
    ,extra = []                 %%  额外参数

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 精英赛个人数据记录
-record(m_arena_elite_log, {
    ver = ?arena_arena_elite_log_ver     %% 版本
    ,period = 0                          %% 周期
    ,max_lev = 1                         %% 历史最高段位
    ,max_score = 1000                    %% 历史最高积分
    ,combat_win_count1 = 0               %% 常规赛总胜场
    ,combat_all_count1 = 0               %% 常规赛总场数
    ,combat_win_count2 = 0               %% 王者赛总胜场
    ,combat_all_count2 = 0               %% 王者赛总场数
    ,max_dps = 0                         %% 历史单场最高伤害
    ,mvp_info = []                       %% mvp次数统计{bid,次数}
    ,winning_streak = 0                  %% 最大连胜数
    ,winning_streak_now = 0              %% 当前连胜数
    ,beast_rivl_info = #arena_elite_role_best{}%% 最强对手信息 [] | #arena_elite_role_best{}

    ,extra = []                          %% 额外参数[{}]
    ,log_zone_id = 0                     %% 战区id
    ,log_rank = 0                        %% 所在赛区自身排名
}).

%% 精英赛阵容数据
-record(m_arena_elite_defens, {
    type = ?m_arena_elite_defens_normal     %% 类型
    ,formations = []                        %% 阵容[{队伍序号, 阵法类型， #formation_pos{}，使用的圣器id}]
}).

%% 精英赛游戏服统计符合条件玩家数量
-record(c_elite_srv_info, {
    type = ?c_arena_elite_srv_ver     %% 类型
    ,sid = <<>>                       %% sid
    ,num = 0                          %% 统计玩家数
    ,world_lev = 0                    %% 世界等级
    ,open_time = 0                    %% 开服时间
    ,merge_srvs = []                  %% 合在一起的服务器sid
}).

%% 竞技角色信息
-record(arena_elite_role, {
    ver = ?arena_arena_elite_role_ver   %% 版本号
    ,id = {0, <<>>}             %%  角色ID
    ,name = <<>>                %%  角色名
    ,lev = 0                    %%  等级 
    ,sex = 0                    %%  性别
    ,gid = {0, <<>>}            %%  联盟ID
    ,gname = <<>>               %%  联盟名称
    ,face = 0                   %%  头像
    ,power = 0                  %%  本赛季最高战力
    ,look_id = 0                %%  形象ID
    ,score = 0                  %%  积分
    ,elite_lev = 0              %%  段位
    ,time = 0                   %%  挑战时间
    ,avatar_id = 0              %%  头像框
    ,is_king = 0                %%  是否获取王者赛资格

    ,defense = []               %%  防御信息[{type, [#arena_elite_rival_defense{}]
    %% 版本2新增
    ,manifesto = []             %%  战斗宣言

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
    ,break_groups = []    %%公会突破技能
}).

%% 中央服角色结构
-record(c_e_role, {
    ver = ?c_arena_arena_elite_role_ver   %% 版本号
    ,id = {0, <<>>}              %%  角色ID
    ,name = <<>>                %%  角色名
    ,power = 0                  %%  本赛季最高战力
    ,lev = 0                    %%  等级
    ,face = 0                   %%  头像
    ,look_id = 0                %%  形象ID
    ,score = 0                  %%  积分
    ,elite_lev = 0              %%  段位
    ,avatar_id = 0              %%  头像框
    ,is_king = 0                %%  是否获取王者赛资格

    %% 版本2增加字段
    ,match_power = 1            %%  匹配战力
    %% 版本3新增字段
    ,all_star = 1               %%  历史最高阵容星数
    ,win_rio = 1                %%  胜率
    ,zid = 1                    %% 战区id

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 对手防御数据
-record(arena_elite_rival_defense, {
    order,              %% 队伍id
    formation_type,     %% 阵法
    hallows_id,         %% 神器id
    hallows_lev,        %% 神器等级
    hallows_skill_lev,  %% 神器技能等级
    partner_infos,       %% 阵法[#arena_partners_info{}]

    hallows_look_id,     %% 神器幻化
    hallows_lucky,       %% 神器幸运值
    hallows_seal,       %% 神器圣印数量
    hallows_all_look_ids = [],   %% 神器所有拥有的幻化皮肤
    extra = []          %% 额外参数
}).

%% 伙伴信息
-record(arena_partners_info, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力

    ,dower_skill = []   %% 天赋技能
    ,set_skill = []     %% 天赋技能

    ,attr               %% 属性
    ,extra = []         %% 额外参数
}).

%% 竞技角色信息
-record(arena_elite_rank, {
    ver = ?arena_arena_elite_rank_ver %% 版本号
    ,rank = 0                   %%  角色ID
    ,id = {0, <<>>}             %%  角色ID
    ,name = <<>>                %%  角色名
    ,power = 0                  %%  本赛季最高战力
    ,lev = 0                    %% 等级
    ,face = 0                   %%  头像
    ,look_id = 0                %%  形象ID
    ,score = 0                  %%  积分
    ,elite_lev = 0              %%  段位
    ,time = 0                   %%  最近一次挑战时间
    ,avatar_id = 0              %%  头像框

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 玩家日志信息
-record(role_arena_elite_log, {
    id = {0, <<>>}            %% 角色id
    ,list = []                %% 日志信息
}).

%% 具体日志信息
-record(arena_elite_log, {
    id = 0                    %%  日志ID
    ,atk_id = {0, <<>>}       %%  进攻方ID
    ,atk_name = <<>>          %%  进攻方名字
    ,atk_face = 0             %%  进攻方头像
    ,atk_lev = 0              %%  进攻方等级
    ,atk_rank = 0             %%  进攻方排名
    ,atk_elite_lev = 0        %%  进攻方段位

    ,def_id = {0, <<>>}       %%  防守方ID
    ,def_name = <<>>          %%  防守方名字
    ,def_face = 0             %%  防守方头像
    ,def_lev = 0              %%  防守方等级
    ,def_rank = 0             %%  防守方排名
    ,def_elite_lev = 0        %%  防守方段位

    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,win_count = 0            %%  胜利次数
    ,lose_count = 0            %%  失败次数
    ,combat_type = 0          %% 战斗类型

    ,replay_list = []         %%  录像列表 [{round, #arena_replay_info{}}]
    ,time = 0                 %%  时间

    ,atk_face_update_time = 0 %% 自定义头像更新时间
    ,atk_face_file = <<>>     %% 自定义头像
    ,def_face_update_time = 0 %% 自定义头像更新时间
    ,def_face_file = <<>>     %% 自定义头像
}).

%% 录像基础数据信息
-record(arena_replay_info, {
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
-record(arena_replay_partner, {
    pos = 0         %% 位置
    ,bid = 0         %% BID
    ,lev = 0         %% 等级
    ,star = 0        %% 星级
    ,ext = []               %% 附加参数
}).

%% 角色段位赛战令信息
-record(m_arena_elite_war_order, {
    ver = ?M_ARENA_ELITE_WAR_ORDER
    ,period = 0        %% 周期数
    ,period_day = 0    %% 周期第几天
    ,end_time = 0      %% 本期的结束时间
    ,win_count = 0      %% 胜场数
    ,rmb_status = 0    %% 是否已激活付费奖励特权
    ,card = []         %% 进阶卡购买情况
    ,lev_reward = []   %% 等级奖励{Id, 普通奖励是否领取, 付费奖励是否领取}
    ,start_time = 0      %% 本期的开始时间
    ,ext = []               %% 附加参数
}).
