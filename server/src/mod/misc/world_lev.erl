%%----------------------------------------------------
%   世界等级
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(world_lev).
-behaviour(gen_server).
-export([
    get_world_lev/0
    ,level_up/2
    ,calc_exp/2
    ,recalc_list_exp/2
    ,quick_info/1
    ,calc_world_lev/1
    ,log/0
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {world_lev = 0, len = 0, min_lev = 0, list = []}).
-include("common.hrl").
-include("role.hrl").
-include("game_assets.hrl").
-define(max_role_num, world_lev_data:get_const(worldlev_number)).

%% @doc 获取世界等级信息（先屏蔽）
-spec get_world_lev() -> pos_integer().
get_world_lev() -> 
    sys_env:get(world_lev, 0).
%%    WorldLev = sys_env:get(world_lev, 0),
%%    case WorldLev >= world_lev_data:get_const(open_world_lev) of
%%        true -> WorldLev;
%%        _ -> 0
%%    end.

%% @doc 角色升级处理
-spec level_up(#role{}, #role{}) -> ok | {ok, #role{}}.
level_up(_OldRole, #role{id = RoleId, lev = Lev}) ->
    info({sync_role_lev, RoleId, Lev}),
    ok.

%% @doc 计算经验加成
-spec calc_exp(#role{}, pos_integer()) -> pos_integer().
calc_exp(#role{lev = _Lev}, Exp) ->
    Exp.
    %% DiffLev = get_world_lev() - Lev,
    %% OpenLev = world_lev_data:get_const(open_lev),
    %% case world_lev_data:get(DiffLev) of 
    %%     #{exp_ratio := Ratio} when Ratio > 0 andalso Lev >= OpenLev ->
    %%         Exp + round(Exp * Ratio / 1000);
    %%     _ ->
    %%         Exp 
    %% end.

%% @doc 重新计算列表中的经验值(展示使用)
-spec recalc_list_exp(#role{}, list()) -> list().
recalc_list_exp(#role{lev = _Lev}, List) ->
    List.
    %% DiffLev = get_world_lev() - Lev,
    %% OpenLev = world_lev_data:get_const(open_lev),
    %% case world_lev_data:get(DiffLev) of 
    %%     #{exp_ratio := Ratio} when Ratio > 0 andalso Lev >= OpenLev ->
    %%         case lists:keyfind(?assets_exp, 1, List) of 
    %%             {Code, Exp} ->
    %%                 lists:keyreplace(Code, 1, List, {Code, Exp + round(Exp * Ratio / 1000)});
    %%             _ ->
    %%                 List 
    %%         end;
    %%     _ ->
    %%         List
    %% end.

%% @doc 获取快速作战信息
-spec quick_info(#role{}) -> tuple().
quick_info(#role{lev = _Lev}) ->
    {0, 0}.
    %% DiffLev = get_world_lev() - Lev,
    %% OpenLev = world_lev_data:get_const(open_lev),
    %% case world_lev_data:get(DiffLev) of 
    %%     #{dun_quick_combat := Num, dun_quick_combat_lose := Lose} when Lev >= OpenLev ->
    %%         {Num, Lose};
    %%     _ -> 
    %%         {0, 0}
    %% end.

%% @doc 日志上报
log() ->
    info(log).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    util:set_timer(log, date:next_diff(23, 0, 0) + util:rand(1, 1800), log),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, load()}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(log, State) ->
    WorldLev = get_world_lev(),
    OpenTime = sys_env:get(open_timestamp),
    Platform = ?l2b(sys_env:get(platform)),
    ZoneId = sys_env:get(zone_id),
    ?INFO("log world_lev:~w, opentime:~w", [WorldLev, OpenTime]),
    log_http:send("service/level", [{open_time, OpenTime}, {lv, WorldLev}, {platform_name, Platform}, {gameserver_no, ZoneId}]),
    util:set_timer(log, date:next_diff(23, 0, 0) + util:rand(1, 1800), log),
    {noreply, State};

handle_info(reload, _State) ->
    {noreply, load()};

%% 同步角色等级
handle_info({sync_role_lev, RoleId, Lev}, State = #state{world_lev = WorldLev, len = Len, min_lev = MinLev, list = List}) ->
    case Lev > MinLev orelse Len < ?max_role_num of 
        true ->
            {_NewWorldLev, NewL, NewMinLev, NewLen} = calc_world_lev_sort(List, RoleId, Lev, Lev, 0, ?max_role_num, 0, []),
            NewWorldLev = calc_world_lev(NewL),
            case NewWorldLev =:= WorldLev of 
                true -> pass;
                _ ->
                    sys_env:set(world_lev, NewWorldLev),
                    cluster_dynamic_group:sync_world_lev(),
                    arena_cluster_mgr:info({change_world_lev, NewWorldLev}),
                    holiday_personal_gift_mgr:info(sync_score_data),
                    role_group:pack_send(world, 10905, {NewWorldLev}),
                    case NewWorldLev == drama_data:get_const(heaven_world_lev) of
                        true ->
                            sys_env:save(holy_eqm_check, true),
                            role_group:apply(world, {partner_holy_eqm, fire, [world_lev]});
                        _ ->
                            skip
                    end
            end,
            {noreply, State#state{world_lev = NewWorldLev, len = NewLen, min_lev = NewMinLev, list = NewL}};
        _ ->
            {noreply, State}
    end;

%% 重新计算世界等级
handle_info(recalc, State = #state{list = List}) ->
    NewWorldLev = calc_world_lev(List),
    sys_env:set(world_lev, NewWorldLev),
    {noreply, State#state{world_lev = NewWorldLev}};

%% gm设置世界等级 用于测试神装引导触发
handle_info(gm_set_lev, State) ->
    NewWorldLev = drama_data:get_const(heaven_world_lev),
    sys_env:set(world_lev, NewWorldLev),
    cluster_dynamic_group:sync_world_lev(),
    arena_cluster_mgr:info({change_world_lev, NewWorldLev}),
    holiday_personal_gift_mgr:info(sync_score_data),
    role_group:pack_send(world, 10905, {NewWorldLev}),
    sys_env:save(holy_eqm_check, true),
    role_group:apply(world, {partner_holy_eqm, fire, [world_lev]}),
    {noreply, State#state{world_lev = NewWorldLev}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

load() ->
    {ok, L} = db:get_all("select rid, srv_id, lev from role order by lev desc limit ?", [?max_role_num], 60000),
    L1 = [{{Rid,SrvId}, Lev} || [Rid,SrvId,Lev] <- L],
    WorldLev = calc_world_lev(L1),
    sys_env:set(world_lev, WorldLev),
    #state{world_lev = WorldLev, list = L1, len = length(L1), min_lev = lists:min([999 | [element(2,I)||I<-L1]])}.

%% 计算世界等级
calc_world_lev_sort([], null, _Lev, MinLev, Len, _MaxLen, Sum, L) ->
    {Sum div Len, lists:reverse(L), MinLev, Len};
calc_world_lev_sort(_T, _RoleId, _Lev, MinLev, Len, Len, Sum, L) ->
    {Sum div Len, lists:reverse(L), MinLev, Len};
calc_world_lev_sort([], RoleId, Lev, MinLev, Len, MaxLen, Sum, L) ->
    calc_world_lev_sort([], null, Lev, min(Lev, MinLev), Len + 1, MaxLen, Sum + Lev, [{RoleId, Lev} | L]);
calc_world_lev_sort([{RoleId, Lev1} | T], null, Lev, MinLev, Len, MaxLen, Sum, L) ->
    calc_world_lev_sort(T, null, Lev, min(Lev1, MinLev), Len + 1, MaxLen, Sum + Lev1, [{RoleId, Lev1} | L]);
calc_world_lev_sort([{RoleId, _} | T], RoleId, Lev, MinLev, Len, MaxLen, Sum, L) ->
    calc_world_lev_sort(T, null, Lev, min(Lev, MinLev), Len + 1, MaxLen, Sum + Lev, [{RoleId, Lev} | L]);
calc_world_lev_sort([{RoleId1, Lev1} | T], RoleId, Lev, MinLev, Len, MaxLen, Sum, L) when Lev1 >= Lev ->
    calc_world_lev_sort(T, RoleId, Lev, min(Lev1, MinLev), Len + 1, MaxLen, Sum + Lev1, [{RoleId1, Lev1} | L]);
calc_world_lev_sort(T, RoleId, Lev, MinLev, Len, MaxLen, Sum, L) ->
    T1 = lists:keydelete(RoleId, 1, T),
    calc_world_lev_sort(T1, null, Lev, min(Lev, MinLev), Len + 1, MaxLen, Sum + Lev, [{RoleId, Lev} | L]).

calc_world_lev([]) -> 
    0;
calc_world_lev(L) ->
    LevL = [Lev || {_, Lev} <- L], 
    do_calc_world_lev(world_lev_data:list_rank(), LevL, 0, 0).
do_calc_world_lev([], _, _N, Lev) ->
    util:floor(Lev);
do_calc_world_lev(_, [], _N, Lev) ->
    util:floor(Lev);
do_calc_world_lev([{_, End, V} | T], L, N, Lev) ->
    {L1, L2} = list_util:split(max(0, End - N), L),
    NewLev = Lev + (lists:sum(L1) / length(L1)) * (V / 1000), 
    %% ?INFO("==~w  end=~w v=~w n=~w lev=~w newlev=~w", [L, End, V, N, Lev, NewLev]),
    do_calc_world_lev(T, L2, End - N, NewLev).
