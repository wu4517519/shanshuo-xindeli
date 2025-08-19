%%----------------------------------------------------
%  个人信息
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(getui_type_bag, 1).         %% 背包
-define(getui_type_energy, 2).      %% 冒险情报
-define(getui_type_world_boss, 3).  %% 世界BOSS
-define(getui_type_dun_hook, 4).    %% 副本挂机奖励

-define(getui_type_batch_champion, 100).  %% 冠军赛推送

%% 个推角色信息
-record(getui_role, {
    id = {0, <<>>}          %% 角色ID
    ,getui_cid = <<>>       %% 个推id
    ,package_name = <<>>    %% 包名
    ,os_name = <<>>         %% 系统名
}).

%% 个推消息
-record(getui_msg, {
    id = {{0,<<>>},0}       %% ID
    ,name = <<>>            %% 名称
    ,timeout = 0            %% 超时时间
    ,ext = []               %% 附加信息
}).
