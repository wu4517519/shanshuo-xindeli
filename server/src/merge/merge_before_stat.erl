%%----------------------------------------------------
% 合服先预处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(merge_before_stat).
-export([
    do/0
    ,switch_main_srv/3
    ,cluster_clear/0
]).
-include("common.hrl").
-include("cluster_dynamic_group.hrl").

%% @doc 合服前需要预处理(如发放奖励、结算等处理）所有参与合服的服都会执行本接口，如果结算是由主服结算的，一定要考虑别执行了多次结算（同一个分组里可能是同时有几个服参与合服的）
-spec do()-> ok.
do() ->
    ?INFO("开始合服结算处理"),
    L = [
        {holiday_mgr, merge_do_rank_award}
        ,{holiday_mgr, merge_do_calc_holiday}
        %% ,{adventure_mine_mgr, merge_reward_srv}
        ,{arena_cluster_mgr, merge_main_role_move_back}
        ,{arena_mgr, notice_merge_reward}
        ,{endless_mgr, notice_merge_reward}
    ],
    sys_env:set(srv_merge_flag, 1), %% 设置服务器合并标识
    sys_env:set(is_maintain, 1), %% 设置服务器合并标识 进入维护状态
    Bin = proto_lib:pack(10310, {?true, ?T("服务器正在进行合服操作，确认后将重启游戏")}),
    role_group:send(world, Bin),
    %% role_query:kick_all_offline(),
    do_do(L, #{}),
    cluster_dynamic_group:info(srv_merge),

    %% 巅峰冠军赛合服处理，主服被合后要把数据迁移到新的主服
    cluster_lib:cast(center, c_arena_peak_champion_mgr, info, [{merge_srv_id, sys_env:get(server_id)}]),

    ok.

%% @doc 主服切换处理 没有发生主服切换不会走到这里（在结算1分钟后执行到)本接口对cluster_dynamic_group使用 cluster_group的可以需要自行想办法处理。目前无法通用
%% 这时候需要把相关的数据从旧主服搬移到新主服上来
-spec switch_main_srv(old_main | new_main | center | zone, OldMainSrv::#cluster_dynamic_srv{}, NewMainSrv::#cluster_dynamic_srv{}) -> ok.
switch_main_srv(old_main, OldMainSrv, NewMainSrv) ->
    ?INFO("合服时 主服变化 旧主服处理：~w  =>  ~w", [OldMainSrv, NewMainSrv]),
    L = [
        {arena_cluster_mgr, move_to_new_main}
        %% ,{adventure_mine_mgr, move_to_new_main}
    ],
    do_do(L, #{old_main => OldMainSrv, new_main => NewMainSrv});
switch_main_srv(new_main, OldMainSrv, NewMainSrv) ->
    ?INFO("合服时 主服变化 新主服处理：~w  =>  ~w", [OldMainSrv, NewMainSrv]),
    L = [
        {sky_ladder_mgr, notice_new_main}
    ],
    do_do(L, #{old_main => OldMainSrv, new_main => NewMainSrv});
switch_main_srv(center, OldMainSrv, NewMainSrv) ->
    ?INFO("合服时 主服变化 中央服处理：~w  =>  ~w", [OldMainSrv, NewMainSrv]),
    L = [
    ],
    do_do(L, #{old_main => OldMainSrv, new_main => NewMainSrv});
switch_main_srv(zone, OldMainSrv, NewMainSrv) ->
    ?INFO("合服时 主服变化 其它子服处理：~w  =>  ~w", [OldMainSrv, NewMainSrv]),
    L = [
    ],
    do_do(L, #{old_main => OldMainSrv, new_main => NewMainSrv}).

%% @doc 跨服清理处理
-spec cluster_clear() -> ok.
cluster_clear() ->
    ?INFO("合服时 被合服跨服信息清空处理", []),
    L = [
    ],
    do_do(L, #{}).

do_do([], _Args) ->
    ok;
do_do([{Mod, Fun} | T], Args) ->
    case catch Mod:Fun(Args) of
        ok -> 
            ok;
        _Err ->
            ?ERR("合服预处理失败：~w:~w err:~w", [Mod, Fun, _Err])
    end,
    do_do(T, Args).
