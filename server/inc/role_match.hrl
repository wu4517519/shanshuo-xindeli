%%----------------------------------------------------
% 角色匹配
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(role_match_min_lev, 15).        %% 最小等级要求
-define(role_match_min_power, 1000).   %% 最小战力要求

-record(role_match, {
    id = {0, <<>>}          %% 角色ID
    ,name = <<>>            %% 角色名
    ,lev = 0                %% 角色等级
    ,power = 0              %% 当前战力
    ,max_power = 0          %% 最大战力
    ,arena_power = 0        %% 竞技场当前战力
    ,arena_max_power = 0    %% 竞技场最大战力
}).
