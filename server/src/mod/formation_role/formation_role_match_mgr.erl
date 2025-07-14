%%----------------------------------------------------
%% 角色阵法匹配进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(formation_role_match_mgr).
-behaviour(gen_server).
-export([call_apply/2, apply/2]).
-export([info/2, cast/2, call/2, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([start_match_pro/0]).
-export([match/3, zone_id_to_match/3, get_role_info/1]).
-record(state, {}).
-include("common.hrl").
-include("formation_role.hrl").
-include("planes.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-define(match_timeout, 5000).  %% 匹配等待超时时间

%% 启动匹配进程
start_match_pro() ->
    do_start_match_pro(10).
do_start_match_pro(0) -> ok;
do_start_match_pro(N) -> 
    start_link(N),
    do_start_match_pro(N - 1).

%% 进程名转换
pro_name({Rid,_}) ->
    pro_name(Rid);
pro_name(1) -> formation_role_match_mgr_1;
pro_name(2) -> formation_role_match_mgr_2;
pro_name(3) -> formation_role_match_mgr_3;
pro_name(4) -> formation_role_match_mgr_4;
pro_name(5) -> formation_role_match_mgr_5;
pro_name(6) -> formation_role_match_mgr_6;
pro_name(7) -> formation_role_match_mgr_7;
pro_name(8) -> formation_role_match_mgr_8;
pro_name(9) -> formation_role_match_mgr_9;
pro_name(10) -> formation_role_match_mgr_10;
pro_name(N) when N > 10 -> pro_name(N rem 10 + 1);
pro_name(_) -> pro_name(1).

%% @doc 同步操作处理
call_apply(Pro, {M, F, A}) ->
    call(Pro, {apply, M, F, A}).

%% @doc 异步操作处理
apply(Pro, {M, F, A}) ->
    info(Pro, {apply, M, F, A}).

%% @doc IFNO信息请求
info(Pro, Info) -> pro_name(Pro) ! Info.

%% @doc CAST信息请求
cast(Pro, Info) -> gen_server:cast(pro_name(Pro), Info).

%% @doc CALL同步调用
call(Pro, Info) ->
    ?CALL(pro_name(Pro), Info).

start_link(N) ->
    gen_server:start_link({local, pro_name(N)}, ?MODULE, [N], []).

init([N]) ->
    ?INFO("[~w] 正在启动[~w]...", [?MODULE, N]),
    process_flag(trap_exit, true),
    put(idx, 0),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;

%% 处理匹配
do_handle_info({match, Match = #{back_pid := BackPid, role_id := RoleId, match_num := MatchNum, func := {M, F, A}}}, State) ->
    case big_world_lib:is_link() of
        true ->
            Idx = put(idx, get(idx) + 1),
            big_world_lib:cast(center, ?MODULE, match, [self(), Idx, Match#{func := undefined}]),
            put({idx, Idx}, {RoleId, BackPid, MatchNum, {M, F, A}, erlang:send_after(?match_timeout, self(), {match_timeout_fail, Idx})});
        _ ->
            case cluster_lib:is_link() of
                true ->
                    Idx = put(idx, get(idx) + 1),
                    cluster_lib:cast(center, ?MODULE, match, [self(), Idx, Match#{func := undefined}]),
                    put({idx, Idx}, {RoleId, BackPid, MatchNum, {M, F, A}, erlang:send_after(?match_timeout, self(), {match_timeout_fail, Idx})});
                _ ->
                    ?DEBUG("未连接中央服", []),
                    callback(BackPid, {M, F, [[false || _ <- lists:seq(1,MatchNum)] | A]})
            end
    end,
    {noreply, State};

%% 匹配失败
do_handle_info({match_timeout_fail, Idx}, State) ->
    case erase({idx, Idx}) of 
        {RoleId, BackPid, MatchNum, {M, F, A}, _TimeRef} ->
            ?ERR("match_timeout_fail===>~w ~w", [Idx, RoleId]),
            callback(BackPid, {M, F, [[false || _ <- lists:seq(1,MatchNum)] | A]});
        _ -> skip 
    end,
    {noreply, State};

%% 获取结果返回
do_handle_info({match_ret, Idx, Ret}, State) ->
    case erase({idx, Idx}) of 
        {_RoleId, BackPid, _MatchNum, {M, F, A}, TimeRef} ->
            catch erlang:cancel_timer(TimeRef),
            callback(BackPid, {M, F, [Ret | A]});
        _ -> skip 
    end,
    {noreply, State};

do_handle_info(_Info, State) ->
    {noreply, State}.

callback({mgr, MgrPid}, {Mod, Fun, Args}) ->
    apply(Mod, Fun, [MgrPid | Args]);
callback({role, RolePid}, MFA) ->
    role_lib:cast(by_pid, RolePid, MFA).

%% @doc 匹配处理
match(MatchPid, Idx, Match = #{powers := Powers}) ->
    MinZone = maps:get(min_zone, Match, 0),
    MaxZone = maps:get(max_zone, Match, 99999),
    TabNames = util:shuffle(zone_id_to_match(MinZone, MaxZone, [])),
    MaxNum = util:rand(15, 50),
    ?DEBUG("match max_num=~w min_zone=~w max_zone=~w powers=~w tabnames=~w", [MaxNum, MinZone, MaxZone, Powers, TabNames]),
    Ret = do_batch_match(Powers, TabNames, MaxNum, Match, []),
    MatchPid ! {match_ret, Idx, Ret}.

do_batch_match([], _TabNames, _MaxNum, _Match, Ret) ->
    lists:reverse(Ret);
do_batch_match([Powers | T], TabNames, MaxNum, Match = #{exclude_roleids := ExcludeRoleIds, role_id := {Rid,SrvId}}, Ret) ->
    case do_match(Powers, TabNames, MaxNum, Match, []) of
        M = #formation_role{id = MatchRoleId = {MatchRid, MatchSrvId}, power = Power} ->
            ?DEBUG("匹配成功:~w:~s powers=~w, lev=~w, zone:~w match=(~w:~s ~w)", [Rid, SrvId, Powers, {maps:get(min_lev, Match, 0), maps:get(max_lev, Match, 999)}, {maps:get(min_zone, Match), maps:get(max_zone, Match)}, MatchRid, MatchSrvId, Power]),
            do_batch_match(T, TabNames, MaxNum, Match#{exclude_roleids := [MatchRoleId | ExcludeRoleIds]}, [M | Ret]);
        _ ->
            do_batch_match(T, TabNames, MaxNum, Match, [false | Ret]) 
    end.

do_match([], _TabNames, _MaxNum, _Match = #{role_id := {Rid,SrvId}}, []) ->
    ?INFO("匹配失败:~w:~s powers=~w, zone:~w lev=~w", [Rid, SrvId, maps:get(powers, _Match), {maps:get(min_zone, _Match), maps:get(max_zone, _Match)}, {maps:get(min_lev, _Match, 0), maps:get(max_lev, _Match, 999)}]),
    false;
do_match([], _TabNames, _MaxNum, _Match, MatchList) ->
    get_role_info(util:rand_list(MatchList));
do_match([{MinPower, MaxPower} | T], TabNames, MaxNum, Match, MatchList) ->
    RoleId = maps:get(role_id, Match),
    MinZone = maps:get(min_zone, Match, 0),
    MaxZone = maps:get(max_zone, Match, 99999),
    MinLev = maps:get(min_lev, Match, 0),
    MaxLev = maps:get(max_lev, Match, 999),
    DoFun = ets:fun2ms(fun(#formation_role_match{id = Id, zone_id = ZoneId, power = Power, lev = MatchLev})
        when MatchLev >= MinLev
        andalso MatchLev =< MaxLev
        andalso Power =< MaxPower
        andalso Power >= MinPower
        andalso ZoneId =< MaxZone
        andalso ZoneId >= MinZone
        andalso Id =/= RoleId
        -> Id
    end),
    NewMatchList = do_match_role(TabNames, DoFun, MaxNum, Match, MatchList),
    case length(NewMatchList) >= MaxNum of
        true ->
            get_role_info(util:rand_list(NewMatchList));
        _ ->
            do_match(T, TabNames, MaxNum, Match, NewMatchList) 
    end.

do_match_role([], _DoFun, _MaxNum, _Match, MatchList) ->
    MatchList;
do_match_role([TabName | T], DoFun, MaxNum, Match, MatchList) ->
    case ets:select(TabName, DoFun, MaxNum + 10) of
        {L, _} ->
            ExcludeRoleIds = maps:get(exclude_roleids, Match, []),
            L1 = [Id || Id <- L, not lists:member(Id, ExcludeRoleIds), not lists:member(Id, MatchList)],
            NewMatchList = L1 ++ MatchList,
            case length(NewMatchList) >= MaxNum of 
                true ->
                    NewMatchList; 
                _ ->
                    do_match_role(T, DoFun, MaxNum, Match, NewMatchList) 
            end;
        _ -> 
            do_match_role(T, DoFun, MaxNum, Match, MatchList) 
    end.

get_role_info(RoleId) ->    
    ?DEBUG("====~w", [RoleId]),
    case ets:lookup(c_formation_role_mgr:tab(RoleId), RoleId) of
        [R] ->
            R;
        _ -> 
            ?ERR("匹配成功, 但获取角色信息失败了:~w", [RoleId]),
            false 
    end.

%% 计算可能出现在的ets 减少ets历遍
zone_id_to_match(MinZone, MaxZone, TabNames) when MaxZone >= MinZone ->
    TabName = c_formation_role_mgr:match_tab(c_formation_role_mgr:zone_id_to_match(MinZone)),
    case lists:member(TabName, TabNames) of
        true ->
            zone_id_to_match(MinZone + ?formation_role_zone_id_match, MaxZone, TabNames);
        _ ->
            zone_id_to_match(MinZone + ?formation_role_zone_id_match, MaxZone, [TabName | TabNames]) 
    end;
zone_id_to_match(_MinZone, MaxZone, TabNames) ->
    TabName = c_formation_role_mgr:match_tab(c_formation_role_mgr:zone_id_to_match(MaxZone)),
    case lists:member(TabName, TabNames) of
        true ->
            TabNames;
        _ ->
            [TabName | TabNames] 
    end.


