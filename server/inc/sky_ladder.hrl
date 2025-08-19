%%----------------------------------------------------
%  天梯
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(m_sky_ladder_ver, 2).

-define(sky_daily_reward_time, {21,0,0}).
-define(sky_ladder_win_reward, sky_ladder_data:get_const(win_reward)).      % 战斗胜利奖励
-define(sky_ladder_lose_reward, sky_ladder_data:get_const(lose_reward)).    % 战斗失败奖励
-define(sky_ladder_best_rank_max,  sky_ladder_data:max_best_rank()).            % 最大奖励排名
-define(sky_ladder_init_robot_num, sky_ladder_data:get_const(max_number)).           % 起始机器人数量
-define(sky_ladder_watch_rank, sky_ladder_data:get_const(watch_rank)).      % 战报选取排名前X的玩家
-define(sky_ladder_watch_time, sky_ladder_data:get_const(watch_time)).      % 战报更新时间
-define(sky_ladder_watch_num, sky_ladder_data:get_const(watch_num)).        % 每次选取大神观战的最大场次

%% 角色天梯赛信息
-record(m_sky_ladder,{
    ver = ?m_sky_ladder_ver
    ,ref_time = 0            %% 下次可刷新时间
    ,combat_time = 0         %% 下次挑战时间
    ,ref_list = []           %% 刷新列表
    ,best_rank = 0            %% 历史最高排名
    ,can_combat_num = sky_ladder_data:get_const(join_times)      %% 今天可挑战次数
    ,had_combat_num = 0      %% 连胜次数
    ,buy_combat_num = 0      %% 今天已购买挑战次数
    ,acc_combat_num = 0      %% 历史累计挑战次数
    ,first_reward = []       %% 排名首通奖励(废弃)
    ,next_reset_nine = 0     %% 下次九点刷新时间
    ,worship = 0             %% 点赞次数
    ,worship_list = []       %% 已点赞人数
    ,season_idx = 0          %% 当前参与的赛季
    ,merge_index = 0         %% 当前排名（用于排名变动较大）
    ,now_combat_num = 0      %% 当前赛季挑战次数
}).

%% @doc 敌方列表信息
-record(sky_ladder_f, {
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
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 阵法等级
    ,hallows_id = 0     %% 圣器ID
    ,pos_info = []      %% 对方上阵伙伴
    ,robot_id = 0       %% 机器人ID >0：为机器人
    ,avatar_id = 0      %% 头像框
    ,look = 0           %% 设置形象
    ,face_update_time = 0   %% 头像更新时间
    ,face_file = <<>>       %% 头像文件
}).

%% 敌方伙伴信息
-record(sky_ladder_f_pos, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,use_skin = 0       %% 品质 (修改为皮肤)
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,speed = 0          %% 速度
    ,atk = 0            %% 攻击
    ,def = 0            %% 防御
    ,hp = 0             %% 气血
    ,attr_ratio = 1000  %% 属性比例
    ,is_robot = 0       %% 是否机器人
}).

%% 天梯角色信息
-record(sky_ladder_role, {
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
    ,rank = 0                   %%  排名
    ,best_rank = 0              %%  最佳排名
    ,time = 0                   %%  上一次挑战时间
    ,avatar_id = 0              %%  头像框
    ,robot_unit = 0             %%  机器人单位
    ,cont_win = 0               %%  连胜次数
    ,face_update_time = 0   %% 头像更新时间
    ,face_file = <<>>       %% 头像文件
}).

%% 天梯排行信息
-record(sky_ladder_rank, {
    rank = 0               %% 排名
    ,id = {0, <<>>}        %% 角色ID
    ,is_fight = 0          %% 是否正在被挑战
    ,fight_rid = {0, <<>>} %% 正在被角色挑战
    ,fight_pid = 0         %% 战斗PID 
}).

%% 角色日志
-record(sky_ladder_role_log, {
    id = {0, <<>>}          %% 角色ID
    ,name = <<>>            %% 角色名称
    ,face = 0               %% 角色头像
    ,logs = []              %% 日志列表
    ,face_update_time = 0   %% 头像更新时间
    ,face_file = <<>>       %% 头像文件
}).

%% 具体日志信息
-record(sky_ladder_pk_log, {
    id = 0                    %%  日志ID
    ,rid = {0, <<>>}          %%  对方角色ID
    ,name = <<>>              %%  对方名称
    ,lev = 0                  %%  对方等级
    ,sex = 0                  %%  对方性别
    ,face = 0                 %%  对方头像
    ,avatar_id = 0            %%  对方头像框
    ,power = 0                %%  对方战力
    ,atk_power = 0            %%  进攻时战力
    ,enemy_old_rank = 0       %%  对方进攻前排名
    ,old_rank = 0             %%  我方进攻前排名
    ,type = 1                 %%  类型 1:进攻 2:防守
    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,replay_id = 0            %%  录像ID
    ,rank_type = 0            %%  变化情况 0不变 1上升 2下降
    ,rank = 0                 %%  变化排名
    ,time = 0                 %%  时间
    ,face_update_time = 0   %% 头像更新时间
    ,face_file = <<>>       %% 头像文件
}).

%% 精彩对决日志
-record(sky_ladder_highlight, {
    id = 0                    %%  日志ID
    ,atk_id = {0, <<>>}       %%  进攻方ID
    ,atk_name = <<>>          %%  进攻方名字
    ,atk_face = 0             %%  进攻方头像
    ,atk_rank = 0             %%  进攻方排名
    ,def_id = {0, <<>>}       %%  防守方ID
    ,def_name = <<>>          %%  防守方名字
    ,def_face = 0             %%  对方头像
    ,def_rank = 0             %%  防守方排名
    ,ret = 1                  %%  结果 1:胜利 2:失败
    ,replay_id = 0            %%  录像ID
    ,time = 0                 %%  时间
    ,atk_face_update_time = 0   %% 头像更新时间
    ,atk_face_file = <<>>       %% 头像文件
    ,def_face_update_time = 0   %% 头像更新时间
    ,def_face_file = <<>>       %% 头像文件
}).

-record(sky_ladder_result, {
    %% 战斗结果
    result = 0
    %% 防守方Id
    , id = {0, <<>>}
    %% 防守方名称
    , def_name = <<>>
    %% 防守方等级
    , def_lev = 0
    %% 防守方头像Id
    , def_face = 0
    %% 防守方改变排名
    , def_change_rank = 0
    %% 防守方现有排名
    , def_rank = 0
    %% 防守方旧排名
    , def_old_rank = 0
    %% 攻击方历史最佳排名是否变化
    , is_change_best_rank = 0
    %% 攻击方改变排名
    , atk_change_rank = 0
    %% 攻击方新排名
    , atk_rank = 0
    %% 攻击方旧排名
    , atk_old_rank = 0
    %% 攻击方连胜次数
    , atk_cont_win = 0
    %% 战斗奖励
    , reward = []
    ,def_face_update_time = 0   %% 头像更新时间
    ,def_face_file = <<>>       %% 头像文件
}).
