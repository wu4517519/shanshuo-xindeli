%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 个性化设置
%%% @end
%%% Created : 13 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------

-define(profile_reward_ver, 1).           % 奖励数据版本号

%% 头像框、聊天框奖励保存
-define(profile_reward_tab, profile_reward).
-define(profile_reward_tab_path, "dets/profile_reward.dets").

%% 时效叠加类型
-define(profile_overlap_cover, 0).               % 覆盖
-define(profile_overlap_acc, 1).                 % 累加

%% 个性设置奖励数据
-record(profile_reward, {
         %% 版本号
         ver = ?profile_reward_ver
         %% 角色Id
        , role_id
         %% 奖励列表[#profile_add{}]
        , add_list = []
}).

%% 奖励列表数据
-record(profile_add, {
        %% 键
        key
        %% 基础Id
        , id
        %% 类型
        , mod
        %% 附加数据
        , ext = #{}
}).
