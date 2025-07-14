%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 七天排行管理进程
%%% @end
%%% Created : 29 Jan 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(days_rank_mgr).

-behaviour(gen_server).

%% API
-export([start_link/0
         , list/1
         , rank_info/2
         , reload/0
         , zero_update/0
         , check_open_type/1
         , check_open_cluster_type/1
         , get_rank_bak/2
         , arena_to_rank/0
         , send_reward/1
         , early_warn/1
         , in_rank/3
        ]).
-export([info/1, cast/1, call/1]).
%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("activity.hrl").
-include("rank.hrl").
-include("log.hrl").
-include("arena.hrl").
-include("role_query.hrl").
-include("var.hrl").

%% 进程状态
-record(state, {
            %% 活动结束定时器
            timer = undefined
            %% 活动提醒定时器
            , warn_timer = undefined
            %% 跨服活动结束定时器
            , cluster_timer = undefined
            %% 跨服活动提醒定时器
            , cluster_warn_timer = undefined
            %% 开关
            , switch = close
           }
       ).

%% Dets表
-define(days_rank_tab, days_rank).
-define(days_rank_tab_path, "dets/days_rank.dets").

%% 系统缓存变量
-define(days_rank_info_env, days_rank_info_env).
-define(days_rank_info_env_def_val, #{status => close, open => [], close => [], finish => []}).

%% 跨服缓存变量
-define(days_rank_cluster_info_env, days_rank_cluster_info_env).
-define(days_rank_cluster_info_env_def_val, #{is_main => ?false, start_time => 0, start_time_zero => 0, status => close, open => [], close => [], finish => []}).

%%%===================================================================
%%% GM
%%%===================================================================
-export([gm_del/1, gm_finish/1, gm_reset/1]).
%% @doc 删除七天排行信息
gm_del(1) ->
    sys_env:del(?days_rank_cluster_info_env),
    days_rank_mgr:info(cluster_open);
gm_del(_) ->
    sys_env:del(?days_rank_info_env).

%% @doc 设置完成排行榜
gm_finish(List) ->
     Info = info(),
    save_info(Info#{finish => List}),
    ok.

%% @doc 设置当前跨服天数
gm_reset(Day) ->
    Info = info_cluster(),
    NewTime = date:unixtime(zero) - ?day_s(max(0, Day-1)),
    NewInfo = Info#{start_time => NewTime, start_time_zero => NewTime},
    cluster_group:group_other_cast(?MODULE, info, [{sync_cluster_info, NewInfo}]),
    save_info_cluster(NewInfo).

%%%===================================================================
%%% 修复
%%%===================================================================
%% @doc 活动修改时间 1服活动延时2天
%%get_sygame_1_time(EndTimeT, <<"sygame_1">>) ->
%%    EndTimeT + 86400*2;
get_sygame_1_time(EndTimeT, _) ->
    EndTimeT.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 七天排行列表
list(1) ->
    case info_cluster() of
        #{status := open, open := OpenL, close := Close} ->
            List = Close ++ OpenL,
            [{Id, ET} || {Id, _ST, ET} <- List];
        _ -> []
    end;
list(_) ->
    case info() of
        #{status := open, open := OpenL, close := Close} ->
            List = Close ++ OpenL,
            [{Id, ET} || {Id, _ST, ET} <- List];
        _ -> []
    end.

%% @doc 排行榜信息
rank_info(Role = #role{}, Id) ->
    case (days_rank:data_mod()):get(Id) of
        #{rank_type := Type, is_cluster := 1} ->
            case info_cluster() of
                Info = #{status := open} ->
                    rank_info(Role, Id, Type, Info);
                _ ->
                    false
            end;
        #{rank_type := Type, is_cluster := 0} ->
            case info() of
                Info = #{status := open} ->
                    rank_info(Role, Id, Type, Info);
                _ ->
                    false
            end;
        _ ->
            false
    end.

rank_info(Role, Id, Type = ?rank_days_arena, #{status := open, open := OpenL, close := CloseL}) ->
    case lists:keyfind(Id, 1, OpenL) of
        {Id, _ST, ET} ->
            ArenaList = arena_lib:list_rank(100),
            RankList = [to_rank_rc(ArenaRole) || ArenaRole <- ArenaList],
            do_rank_info(Role, Type, ET, RankList);
        _ ->
            case lists:keyfind(Id, 1, CloseL) of
                {Id, _ST, ET} ->
                    case get_rank_bak(by_id, Id) of
                        {ok, #{rank := #rank{list = RankList}}} ->
                            do_rank_info(Role, Type, ET, RankList);
                        [] ->
                            {ok, ET, 0, []};
                        _ ->
                            false
                    end;
                _ ->
                    false
            end
    end;
rank_info(Role, Id, Type, #{status := open, open := OpenL, close := CloseL})  ->
    case lists:keyfind(Id, 1, OpenL) of
        {Id, _ST, ET} ->
            NewType = case Type of
                          ?rank_days_dungeon -> ?rank_dungeon;
                          ?rank_days_star_tower -> ?rank_star_tower;
                          ?rank_days_role_power -> ?rank_role_power;
                          ?rank_days_endless_round -> ?rank_endless_round;
                          ?rank_days_gemstone_power -> ?rank_gemstone_power;
                          ?rank_days_cross_role_power -> ?rank_cross_role_power;
%%                          ?rank_days_cross_hallows -> ?rank_cross_hallows;
                          _ -> Type
                      end,
            RankList = rank:list(NewType),
            do_rank_info(Role, Type, ET, RankList);
        _ ->
            case lists:keyfind(Id, 1, CloseL) of
                {Id, _ST, ET} ->
                    case get_rank_bak(by_id, Id) of
                        {ok, #{rank := #rank{list = RankList}}} ->
                            do_rank_info(Role, Type, ET, RankList);
                        [] ->
                            {ok, ET, 0, []};
                        _ ->
                            false
                    end;
                _ ->
                    false
            end
    end.
%%rank_info(Role, Id, Type, #{status := open, open := OpenL, close := CloseL}) ->
%%    List = OpenL ++ CloseL,
%%    case lists:keyfind(Id, 1, List) of
%%        {Id, _ST, ET} ->
%%            RankList = rank:list(Type),
%%            do_rank_info(Role, Type, ET, RankList);
%%        _ ->
%%            false
%%    end.

do_rank_info(Role = #role{}, Type, ET, RankList) ->
    do_rank_info(Role, Type, ET, RankList, 3, []).

do_rank_info(#role{id = Rid}, Type, ET, RankList, Num, Acc) when Num =< 0->
    Idx = rank:idx(Type, Rid, RankList),
    {ok, ET, Idx, Acc};
do_rank_info(Role = #role{}, Type, ET, RankList, Num, Acc) ->
    case rank:rank(Type, Num, RankList) of
        {ok, #rank_rc{name = Name, lev = Lev, face_id = FaceId, rid = FstRid, srv_id = FstSrvId, avatar_bid = AvatarId}} ->
            NewAcc = [{Num, Name, Lev, FaceId, AvatarId, FstRid, FstSrvId} | Acc],
            do_rank_info(Role, Type, ET, RankList, Num - 1, NewAcc);
        _Other ->       % 显示时间
            do_rank_info(Role, Type, ET, RankList, Num - 1, Acc)
    end.

%% @doc 检查开启状态
check_open_cluster(Types = [_ | _]) ->
    case info_cluster() of
        #{status := open, open := List} ->
            check_open(Types, List, []);
        _ -> []
    end.
check_open(Types = [_ | _]) ->
    case info() of
        #{status := open, open := List} ->
            check_open(Types, List, []);
        _ -> []
    end.
check_open(Type, List) ->
    case (days_rank:data_mod()):type_id(Type) of
        Id when is_integer(Id) ->
            case lists:keyfind(Id, 1, List) of
                Tuple when is_tuple(Tuple) ->
                    [#{type => Type, id => Id}];
                _ ->
                    []
            end;
        Undef ->
            ?ERR("不存在的七天排行榜类型Type:~w,~w", [Type, Undef]),
            []
    end.
check_open([], _List, Acc) -> Acc;
check_open([Type | Rest], List, Acc) ->
    NewAcc = case check_open(Type, List) of
                 RtnL = [_ | _] ->
                     RtnL ++ Acc;
                 _ -> Acc
             end,
    check_open(Rest, List, NewAcc).

%% @doc 检查开启类型
check_open_type(Types = [_ | _]) ->
    case check_open(Types) of
        OpenTypes = [_ | _] ->
            [RankType || #{type := RankType} <- OpenTypes];
        _ -> []
    end;
check_open_type(Type) ->
    check_open([Type]).

%% @doc 检查跨服开启类型
check_open_cluster_type(Types = [_ | _]) ->
    case check_open_cluster(Types) of
        OpenTypes = [_ | _] ->
            [RankType || #{type := RankType} <- OpenTypes];
        _ -> []
    end;
check_open_cluster_type(Type) ->
    check_open_cluster([Type]).

%% 跨服是否开启
is_open_cluster() ->
    case info_cluster() of
        #{status := open} -> true;
        _ -> false
    end.
%% 七天榜是否开启
is_open() ->
    case info() of
        #{status := open} -> true;
        _ -> false
    end.

%% @doc 重载
reload() ->
    gen_server:cast(?MODULE, reload),
    ok.

%% @doc 重载
reload_cluster() ->
    gen_server:cast(?MODULE, reload_cluster),
    ok.

%% @doc 0点更新
zero_update() ->
    reload(),
    reload_cluster().

%% @doc 启动进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_data() of
        ok ->
            OpenTime = sys_env:srv_open_time(),
            OpenCfg = date:datetime_to_seconds((days_rank:data_mod()):get_const(open_time)),
            Info = #{finish := Finish} = info(),
            ServerId = sys_env:get(server_id),   %% 增加排行榜类型时，25服仍在活动范围内，故屏蔽
            case OpenTime >= OpenCfg andalso ServerId =/= <<"sygame_25">> of
                true ->                         % 大于指定时间才开放
                    Now = date:unixtime(),
                    EndTimeT = date:parse_time((days_rank:data_mod()):get_const(end_time)),
                    EndTime = get_sygame_1_time(EndTimeT, sys_env:get(server_id)),
                    case Now >= EndTime of
                        false ->
                            {OpenL, CloseL} = open_list(Finish),
                            {NewInfo, Timer, WarnTimer} =
                                case OpenL of
                                    [_ | _] ->
                                        activity_global:set_activity(?activity_days_rank, ?activity_status_start, []),
                                        {Ref, WarnRef}= init_timer(OpenL),
                                        {Info#{status => open, open => OpenL, close => CloseL}, Ref, WarnRef};
                                    _ ->
                                        {Info#{status => close}, undefined, undefined}
                                end,
                            save_info(NewInfo),
                            ?INFO("[~w] 启动完成Now:~w, Endtime:~w, Info:~w", [?MODULE, Now, EndTime, NewInfo]),
                            {ok, init_cluster(#state{timer = Timer, warn_timer = WarnTimer})};
                        _ ->                    %% 已过活动时间，直接设置所有奖励已发放
                            NewInfo = default_close(Info, 0),
                            save_info(NewInfo),
                            ?INFO("[~w] 启动完成Now:~w, Endtime:~w, Info:~w", [?MODULE, Now, EndTime, NewInfo]),
                            {ok, init_cluster(#state{})}
                    end;
                false ->
                    NewInfo = default_close(Info, 0),
                    save_info(NewInfo),
                    ?INFO("[~w] 启动完成OpenTime:~w, Cfg:~w, Info:~w", [?MODULE, OpenTime, OpenCfg, NewInfo]),
                    {ok, init_cluster(#state{})}
            end;
        Err ->
            ?ERR("[~w]启动失败[Err:~w]", [?MODULE, Err]),
            {stop, abnormal}
    end.

handle_call(_Request, _From, State) ->
    Reply = ok,
    {reply, Reply, State}.

%% 重载
handle_cast(reload, State = #state{timer = Timer, warn_timer = WarnTimer}) ->
    cancel_timer(Timer),
    cancel_timer(WarnTimer),
    Info = #{finish := Finish} = info(),
    {OpenL, CloseL} = open_list(Finish),
    {NewInfo, NextTimer, NextWarnTimer} =
        case OpenL of
            [_ | _] ->
                [{Id, _, _} | _] = lists:keysort(3, OpenL),
                open_ico(Id),
                {Ref, WarnRef} = init_timer(OpenL),
                NInfo = Info#{status => open, open => OpenL, close => CloseL},
                ?INFO("七天排行重载，开放排行榜:~w", [NInfo]),
                {NInfo, Ref, WarnRef};
            _ ->
                ?INFO("七天排行已关闭:~w", [Info]),
                {Info, undefined, undefined}
        end,
    save_info(NewInfo),
    role_group:apply(world, {days_rank, zero_flush, []}),
    {noreply, State#state{timer = NextTimer, warn_timer = NextWarnTimer}};

%% 重载
handle_cast(reload_cluster, State = #state{cluster_timer = Timer, cluster_warn_timer = WarnTimer}) ->
    case info_cluster() of
        Info = #{finish := Finish, is_main := ?true} ->
            cancel_timer(Timer),
            cancel_timer(WarnTimer),
            {OpenL, CloseL} = open_list_cluster(Finish),
            {NewInfo, NextTimer, NextWarnTimer} =
                case OpenL of
                    [_ | _] ->
                        open_cluster_ico(),
                        {Ref, WarnRef} = init_timer(OpenL),
                        NInfo = Info#{status => open, open => OpenL, close => CloseL},
                        ?INFO("七天排行重载，开放排行榜:~w", [NInfo]),
                        {NInfo, Ref, WarnRef};
                    _ ->
                        ?INFO("七天排行已关闭:~w", [Info]),
                        {Info, undefined, undefined}
                end,
            save_info_cluster(NewInfo),
            cluster_group:group_other_cast(?MODULE, info, [{sync_cluster_info, NewInfo}]),
            {noreply, State#state{cluster_timer = NextTimer, cluster_warn_timer = NextWarnTimer}};
        _ ->
            {noreply, State}
    end;

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 单个排行榜结束
handle_info({close, Id}, State = #state{timer = Timer, warn_timer = WarnTimer}) ->
    cancel_timer(Timer),
    cancel_timer(WarnTimer),
    Info = #{finish := Finish} = info(),
    case lists:member(Id, Finish) of
        false ->
            ?INFO("发放七天排行奖励Id:~w", [Id]),
            send_reward(Id),
            ok;
        _ ->
            ?ERR("已发放过七天排行奖励Id:~w, Info:~w", [Id, Info]),
            ok
    end,
    NewFinish = [Id | Finish],                  % 不管奖励是否发放成功，Id必须添加到Finish中，防止死循环
    {OpenL, CloseL} = open_list(NewFinish),
    {NewInfo, NextTimer, NextWarnTimer} =
        case OpenL of
            [] ->
                close_ico(),
%%                send_avatar_reward(),
%%                ClearRankL = [],
%%                rank_mgr:clear(ClearRankL),
                Now = date:unixtime(),
                NInfo = Info#{status => close, open => OpenL, close => CloseL, finish => NewFinish, end_time => Now},
                ?INFO("七天排行Id:~w关闭，关闭七天排行活动:~w", [Id, NInfo]),
                {NInfo, undefined, undefined};
            _ ->
                [{NewId, _, _} | _] = lists:keysort(3, OpenL),
                open_ico(NewId),
                {NextRef, NextWarnRef}= init_timer(OpenL),
                NInfo = Info#{status => open, open => OpenL, close => CloseL, finish => NewFinish},
                ?INFO("七天排行Id:~w关闭，Info:~w", [Id, NInfo]),
                {NInfo, NextRef, NextWarnRef}
        end,
    save_info(NewInfo),
    {noreply, State#state{timer = NextTimer, warn_timer = NextWarnTimer}};
%% 单个排行榜结束
handle_info({close_cluster, Id}, State = #state{cluster_timer = Timer, cluster_warn_timer = WarnTimer}) ->
    case info_cluster() of
        Info = #{finish := Finish, is_main := ?true} ->
            cancel_timer(Timer),
            cancel_timer(WarnTimer),
            case lists:member(Id, Finish) of
                false ->
                    ?INFO("发放七天排行奖励Id:~w", [Id]),
                    send_reward(Id),
                    ok;
                _ ->
                    ?ERR("已发放过七天排行奖励Id:~w, Info:~w", [Id, Info]),
                    ok
            end,
            NewFinish = [Id | Finish],                  % 不管奖励是否发放成功，Id必须添加到Finish中，防止死循环
            {OpenL, CloseL} = open_list_cluster(NewFinish),
            {NewInfo, NextTimer, NextWarnTimer} =
                case OpenL of
                    [] ->
                        close_cluster_ico(),
%%                send_avatar_reward(),
%%                        ClearRankL = [?rank_cross_endless, ?rank_days_cross_gemstone, ?rank_days_cross_recruit, ?rank_days_cross_loss_gold, ?rank_days_cross_divination],
%%                        rank_mgr:clear(ClearRankL),
                        Now = date:unixtime(),
                        NInfo = Info#{status => close, open => OpenL, close => CloseL, finish => NewFinish, end_time => Now},
                        ?INFO("七天排行Id:~w关闭，关闭七天排行活动:~w", [Id, NInfo]),
                        {NInfo, undefined, undefined};
                    _ ->
                        {NextRef, NextWarnRef}= init_timer(OpenL),
                        NInfo = Info#{status => open, open => OpenL, close => CloseL, finish => NewFinish},
                        ?INFO("七天排行Id:~w关闭，Info:~w", [Id, NInfo]),
                        {NInfo, NextRef, NextWarnRef}
                end,
            save_info_cluster(NewInfo),
            cluster_group:group_other_cast(?MODULE, info, [{sync_cluster_info, NewInfo}]),
            {noreply, State#state{cluster_timer = NextTimer, cluster_warn_timer = NextWarnTimer}};
        _ ->
            {noreply, State}
    end;

handle_info({warn, Id}, State = #state{warn_timer = WarnTimer, cluster_warn_timer = ClWarnTimer}) ->
    case (days_rank:data_mod()):get(Id) of
        #{is_cluster := 1} ->
            cancel_timer(ClWarnTimer),
            early_warn(Id),
            {noreply, State#state{cluster_warn_timer = undefined}};
        _ ->
            cancel_timer(WarnTimer),
            early_warn(Id),
            {noreply, State#state{warn_timer = undefined}}
    end;
handle_info(cluster_open, State) ->
    case cluster_group:is_main() of
        true ->
            case info_cluster() of
                Info = #{start_time := 0} ->   %% 屏蔽跨服排行
                    Now = date:unixtime(),
                    NewInfo0 = default_close(Info, 1),
                    NewInfo = NewInfo0#{start_time => Now, start_time_zero => date:unixtime(zero), is_main => ?true},
                    save_info_cluster(NewInfo),
                    ?INFO("[~w] 启动完成Now:~w, Info:~w", [?MODULE, Now, NewInfo]),
                    {noreply, State};
%%                    OpenCfg = date:datetime_to_seconds((days_rank:data_mod()):get_const(cluster_open_time)),
%%                    Now = date:unixtime(),
%%                    Platform = sys_env:get(platform),
%%                    case Platform == "sygame" andalso OpenCfg > Now of
%%                        false -> %% 大于指定时间才会开放
%%                            NewInfo0 = Info#{start_time => Now, start_time_zero => date:unixtime(zero), is_main => ?true, finish => []},
%%                            save_info_cluster(NewInfo0),
%%                            {OpenL, CloseL} = open_list_cluster([]),
%%                            {NewInfo, Timer, WarnTimer} =
%%                                case OpenL of
%%                                    [_ | _] ->
%%                                        activity_global:set_activity(?activity_days_cluster_rank, ?activity_status_start, []),
%%                                        {Ref, WarnRef}= init_timer(OpenL),
%%                                        {NewInfo0#{status => open, open => OpenL, close => CloseL}, Ref, WarnRef};
%%                                    _ ->
%%                                        {NewInfo0#{status => close}, undefined, undefined}
%%                                end,
%%                            save_info_cluster(NewInfo),
%%                            ?INFO("[~w] 开启七日跨服排行 Info:~w", [?MODULE, NewInfo]),
%%                            cluster_group:group_other_cast(?MODULE, info, [{sync_cluster_info, NewInfo}]),
%%                            {noreply, State#state{cluster_timer = Timer, cluster_warn_timer = WarnTimer}};
%%                        _ ->
%%                            NewInfo0 = default_close(Info, 1),
%%                            NewInfo = NewInfo0#{start_time => Now, start_time_zero => date:unixtime(zero), is_main => ?true},
%%                            save_info_cluster(NewInfo),
%%                            ?INFO("[~w] 启动完成Now:~w, Info:~w", [?MODULE, Now, NewInfo]),
%%                            {noreply, State}
%%                    end;
                Info  ->
                    cluster_group:group_other_cast(?MODULE, info, [{sync_cluster_info, Info}]),
                    {noreply, State}
            end;
        _ -> {noreply, State}
    end;
handle_info({sync_cluster_info, Info}, State = #state{cluster_timer = Timer, cluster_warn_timer = WarnTimer}) when is_map(Info)->
    ?DEBUG("sync_cluster_info ~w",[Info]),
    case cluster_group:is_main() of
        false ->
            cancel_timer(Timer),
            cancel_timer(WarnTimer),
            Open = maps:get(open, Info, []),
            NWarnTimer =
                case Open of
                    [_|_] ->
                        open_cluster_ico(),
                        init_warn_timer(Open);
                    _ ->
                        close_cluster_ico(),
                        undefined
                end,
            save_info_cluster(Info#{is_main => ?false}),
            {noreply, State#state{cluster_timer = undefined, cluster_warn_timer = NWarnTimer}};
        _ ->
            {noreply, State}
    end;
handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, #state{switch = Switch, timer = Timer, warn_timer = WarnTimer, cluster_timer = ClTimer, cluster_warn_timer = ClWarnTimer}) ->
    cancel_timer(Timer),
    cancel_timer(WarnTimer),
    cancel_timer(ClTimer),
    cancel_timer(ClWarnTimer),
    ?INFO("[~w]完成关闭:~w,switch:~w", [?MODULE, Reason, Switch]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% 管理进程启动时，尚未加入跨服，留在连接时再同步
init_cluster(State) ->
    case info_cluster() of
        Info = #{start_time := StartTime, is_main := ?true, finish := Finish} when StartTime =/= 0 ->
            Now = date:unixtime(),
            EndTime = parse_time((days_rank:data_mod()):get_const(cluster_end_time)),
            case Now >= EndTime of
                false ->
                    {OpenL, CloseL} = open_list_cluster(Finish),
                    {NewInfo, Timer, WarnTimer} =
                        case OpenL of
                            [_ | _] ->
                                activity_global:set_activity(?activity_days_cluster_rank, ?activity_status_start, []),
                                {Ref, WarnRef}= init_timer(OpenL),
                                {Info#{status => open, open => OpenL, close => CloseL}, Ref, WarnRef};
                            _ ->
                                {Info#{status => close}, undefined, undefined}
                        end,
                    save_info_cluster(NewInfo),
                    ?INFO("[~w] 启动完成Now:~w, Endtime:~w, Info:~w", [?MODULE, Now, EndTime, NewInfo]),
                    State#state{cluster_timer = Timer, cluster_warn_timer = WarnTimer};
                _ ->
                    NewInfo = default_close(Info, 1),
                    save_info_cluster(NewInfo),
                    ?INFO("[~w] 启动完成Now:~w, Endtime:~w, Info:~w", [?MODULE, Now, EndTime, NewInfo]),
                    State
            end;
        _ ->   %% 非主服的或活动没开的不做发奖励处理
            State
    end.

%% @doc 载入数据
load_data() ->
    {ok, ?days_rank_tab} = dets:open_file(?days_rank_tab, [{file, ?days_rank_tab_path}, {keypos, 1}]),
    ?days_rank_tab = ets:new(?days_rank_tab, [set, named_table, public, {keypos, 1}]),
    dets:to_ets(?days_rank_tab, ?days_rank_tab),
    ok.

%% @doc 备份排行信息
save_rank_bak(Id, Type, Rank) ->
    log_rank:save(Rank),
    Obj = {Id, #{type => Type, rank => Rank}},
    ets:insert(?days_rank_tab, Obj),
    dets:insert(?days_rank_tab, Obj),
    ok.

%% @doc 查询备份排行榜
get_rank_bak(by_id, Id) ->
    case catch ets:lookup(?days_rank_tab, Id) of
        [{Id, #{type := Type, rank := Rank}}] ->
            {ok, #{id => Id, type => Type, rank => Rank}};
        [] -> [];
        Err ->
            ?ERR("Id:~w查询备份排行榜信息错误:~w", [Id, Err]),
            false
    end;
get_rank_bak(by_type, Type) ->
    case (days_rank:data_mod()):type_id(Type) of
        Id when is_integer(Id) ->
            get_rank_bak(by_id, Id);
        Undef ->
            ?ERR("Type:~w没有对应的排行榜Id:~w", [Type, Undef]),
            false
    end.

%% @doc 七天排行信息
info() ->
    sys_env:get(?days_rank_info_env, ?days_rank_info_env_def_val).

%% @doc 保存七天排行信息
save_info(Val) ->
    sys_env:save(?days_rank_info_env, Val).

%% @doc 七天排行信息
info_cluster() ->
    sys_env:get(?days_rank_cluster_info_env, ?days_rank_cluster_info_env_def_val).

%% @doc 保存七天排行信息
save_info_cluster(Val) ->
    sys_env:save(?days_rank_cluster_info_env, Val).

%% @doc 取消定时器
cancel_timer(Ref) when is_reference(Ref) ->
    catch erlang:cancel_timer(Ref),
    ok;
cancel_timer(_Ref) ->
    ok.

%% @doc 初始化定时器
init_timer([]) -> {undefined, undefined};
init_timer(OpenList) ->
    case lists:keysort(3, OpenList) of
        [{Id, _ST, ET} | _] ->
            Now = date:unixtime(),
            NextT = max(date:diff(second, ET, Now), 1),
            ?INFO("距离排行榜[Id:~w]奖励时间[Diff:~w]", [Id, NextT]),
            WarnRef = case date:diff(second, ET, Now) - ?hour_s(2) of
                          NextWarnT when is_integer(NextWarnT) andalso NextWarnT > 0 ->
                              erlang:send_after(NextWarnT* 1000, ?MODULE, {warn, Id});   %% 提前两个小时提醒
                          _ ->
                              undefined
                      end,
            CloseRef = case (days_rank:data_mod()):get(Id) of
                           #{is_cluster := 1} ->
                               erlang:send_after(NextT * 1000, ?MODULE, {close_cluster, Id});
                           _ ->
                               erlang:send_after(NextT * 1000, ?MODULE, {close, Id})
                       end,
            {CloseRef, WarnRef};
        SortL ->
            ?ERR("定时器初始化错误:~w", [SortL]),
            {undefined, undefined}
    end.

%% 初始化提醒定时器，仅用于非主服跨服提醒
init_warn_timer(OpenList) ->
    case lists:keysort(3, OpenList) of
        [{Id, _ST, ET} | _] ->
            Now = date:unixtime(),
            NextT = max(date:diff(second, ET, Now), 1),
            ?INFO("距离排行榜[Id:~w]奖励时间[Diff:~w]", [Id, NextT]),
            WarnRef = case date:diff(second, ET, Now) - ?hour_s(2) of
                          NextWarnT when is_integer(NextWarnT) andalso NextWarnT > 0 ->
                              erlang:send_after(NextWarnT* 1000, ?MODULE, {warn, Id});   %% 提前两个小时提醒
                          _ ->
                              undefined
                      end,
            WarnRef;
        SortL ->
            ?ERR("定时器初始化错误:~w", [SortL]),
            undefined
    end.

%% @doc 开放的排行榜列表
open_list_cluster(Finish) ->
    Now = date:unixtime(),
    List = (days_rank:data_mod()):list(1),
    open_list(List, Now, Finish, [], []).
open_list(Finish) ->
    Now = date:unixtime(),
    List = (days_rank:data_mod()):list(0),
    open_list(List, Now, Finish, [], []).
open_list([], _Time, _Finish, OpenL, CloseL) -> {OpenL, CloseL};
open_list([#{id := Id, start_time := STCfg, end_time := ETCfg} | Rest], Now, Finish, OpenL, CloseL) ->
    ST = parse_time(STCfg),
    ETT = parse_time(ETCfg),
    ET = get_sygame_1_time(ETT, sys_env:get(server_id)),
    if
        Now >= ET ->                            % 已关闭的排行
            case lists:member(Id, Finish) of
                true ->
                    NewCloseL = [{Id, ST, ET} | CloseL],
                    open_list(Rest, Now, Finish, OpenL, NewCloseL);
                false ->                        % 未发放奖励，放在开放列表
                    NewOpenL = [{Id, ST, ET} | OpenL],
                    open_list(Rest, Now, Finish, NewOpenL, CloseL)
            end;
        Now >= ST andalso ET > Now ->           % 正在开的排行
            case lists:member(Id, Finish) of
                true ->
                    open_list(Rest, Now, Finish, OpenL, CloseL);
                _ ->
                    NewOpenL = [{Id, ST, ET} | OpenL],
                    open_list(Rest, Now, Finish, NewOpenL, CloseL)
            end;
        true ->
            open_list(Rest, Now, Finish, OpenL, CloseL)
    end;
open_list([Data | Rest], Now, Finish, OpenL, CloseL) ->
    ?ERR("七天排行配置有误:~w", [Data]),
    open_list(Rest, Now, Finish, OpenL, CloseL).

%% @doc 开放图标
open_ico(Id) ->
    Icon = maps:get(main_ico, (days_rank:data_mod()):get(Id), 0),
    ?DEBUG("open=~w===icon=~w", [Id, Icon]),
    activity_global:set_activity(?activity_days_rank, ?activity_status_start, [0], [{?activity_ext_name, Icon, <<>>}]),
    activity_global:broadcast_activity(?activity_days_rank, world),
    ok.

%% @doc 关闭图标
close_ico() ->
    activity_global:set_activity(?activity_days_rank, ?activity_status_end, []),
    activity_global:broadcast_activity(?activity_days_rank, world),
    ok.

%% @doc 开放图标
open_cluster_ico() ->
    activity_global:set_activity(?activity_days_cluster_rank, ?activity_status_start, []),
    activity_global:broadcast_activity(?activity_days_cluster_rank, world),
    ok.

%% @doc 关闭图标
close_cluster_ico() ->
    activity_global:set_activity(?activity_days_cluster_rank, ?activity_status_end, []),
    activity_global:broadcast_activity(?activity_days_cluster_rank, world),
    ok.

%% @doc 获取排行榜
rank(Id) ->
    case (days_rank:data_mod()):get(Id) of
        #{rank_type := ?rank_days_dungeon} ->
            {ok, rank_mgr:lookup(?rank_dungeon)};
        #{rank_type := ?rank_days_star_tower} ->
            {ok, rank_mgr:lookup(?rank_star_tower)};
        #{rank_type := ?rank_days_role_power} ->
            {ok, rank_mgr:lookup(?rank_role_power)};
        #{rank_type := ?rank_days_arena} ->
            Rank = arena_to_rank(),
            {ok, Rank};
        #{rank_type := ?rank_days_gemstone_power} ->
            {ok, rank_mgr:lookup(?rank_gemstone_power)};
        #{rank_type := ?rank_days_endless_round} ->
            {ok, rank_mgr:lookup(?rank_endless_round)};
        #{rank_type := ?rank_days_cross_role_power} ->
            {ok, rank_mgr:lookup(?rank_cross_role_power)};
%%        #{rank_type := ?rank_days_cross_hallows} ->
%%            {ok, rank_mgr:lookup(?rank_cross_hallows)};
        #{rank_type := Type} ->
            {ok, rank_mgr:lookup(Type)};
        _ ->
            ?ERR("未知的排行榜编号id:~w", [Id]),
            false
    end.

%% @doc 竞技场排名转换成通用排名格式
-spec arena_to_rank() -> #rank{}.
arena_to_rank() ->
    RankL = arena_lib:list_rank(100),
    arena_to_rank(RankL).
arena_to_rank(RankL) ->
    List = [to_rank_rc(ArenaRole) || ArenaRole <- RankL],
    Len = length(List),
    #rank{type = ?rank_days_arena, list = List, len = Len}.

%% @doc 转换成排名数据
to_rank_rc(#arena_role{id = {Rid, SrvId}, rank = Rank, name = Name, face = FaceId, lev = Lev, power = Power, score = Score}) ->
    #rank_rc{id = {Rid, SrvId}, rid = Rid, srv_id = SrvId, name = Name, lev = Lev, face_id = FaceId, power = Power, idx = Rank, val1 = Score}.

%% @doc 发放排名奖励
send_reward(Id) ->
    case rank(Id) of
        {ok, Rank = #rank{list = List, type = Type}} ->
            case rank:rank(Type, 1, List) of
                {ok, First = #rank_rc{}} ->
                    send_type_reward(Id, Type, First, List),
                    save_rank_bak(Id, Type, Rank);
                Other ->
                    ?ERR("排行榜id:~w没有第1名:~w，不发放奖励", [Id, Other]),
                    false
            end;
        Other ->
            ?ERR("排行榜id:~w没有第1名:~w，不发放奖励", [Id, Other]),
            false
    end.

send_type_reward(_Id, _Type, _First, []) ->
    ok;
send_type_reward(Id, Type = ?rank_dungeon, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 剧情通关小于XX不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(dugeon_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = ?T("（剧情没有通关指定关卡数，无法获得第一名奖励，即领取第二名奖励）"),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type = ?rank_star_tower, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 星命塔通关X关以下不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(tower_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = util:fbin(?T("（星命塔通关小于~w，无法获得第一名奖励，即领取第二名奖励）"), [(days_rank:data_mod()):get_const(tower_limit)]),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type = ?rank_days_arena, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 竞技场杯数X以下不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(arena_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = util:fbin(?T("（竞技场杯数小于~w，无法获得第一名奖励，即领取第二名奖励）"), [(days_rank:data_mod()):get_const(arena_limit)]),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type = ?rank_role_power, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 角色战力X以下不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(team_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = util:fbin(?T("（角色战力小于~w，无法获得第一名奖励，即领取第二名奖励）"), [(days_rank:data_mod()):get_const(team_limit)]),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type = ?rank_days_partner, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 英雄战力X以下不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(partner_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = util:fbin(?T("（英雄总战力小于~w，无法获得第一名奖励，即领取第二名奖励）"), [(days_rank:data_mod()):get_const(partner_limit)]),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type = ?rank_days_adventure, First = #rank_rc{id = Rid, val1 = Val1, idx = Idx}, [#rank_rc{id = Rid} | Rest]) ->
    %% 神界冒险探索度X以下不能获得第一名奖励，只能获得第二的奖励
    case Val1 >= (days_rank:data_mod()):get_const(advanture_limit) of
        true ->
            send_mail_reward(Id, Type, Idx, Rid, <<>>);
        false ->                                % 第二名奖励
            Msg = util:fbin(?T("（神界冒险探索度小于~w，无法获得第一名奖励，即领取第二名奖励）"), [(days_rank:data_mod()):get_const(advanture_limit)]),
            send_mail_reward(Id, Type, Idx + 1, Rid, Msg)
    end,
    send_type_reward(Id, Type, First, Rest);
send_type_reward(Id, Type, First, [#rank_rc{id = Rid, idx = Idx} | Rest]) ->
    send_mail_reward(Id, Type, Idx, Rid, <<>>),
    send_type_reward(Id, Type, First, Rest).

%% @doc 发送邮件奖励
send_mail_reward(Id, Type, Idx, Rid, Msg) ->
    case Idx > (days_rank:data_mod()):get_const(reward_limit) of
        false ->
            case (days_rank:data_mod()):reward({Id, Idx}) of
                Cfg when is_map(Cfg) ->
                    send_mail(Type, Idx, Rid, Cfg, Msg);
                Undef ->
                    ?ERR("未知的七天排行奖励id:~w, Idx:~w, Undef:~w", [Id, Idx, Undef]),
                    ok
            end;
        _ ->
            ok
    end.

send_mail(Type, Idx, Rid, Cfg, Msg) ->
    Subject = maps:get(subject, Cfg, <<>>),
    Rewards = maps:get(rewards, Cfg, []),
    Cnt = try
              ContentCfg = maps:get(content, Cfg, <<>>),
              util:fbin(ContentCfg, [Idx])
          catch
              Type : Reason ->
                  ?ERR("Type:~w,Reason:~w,type:~w,idx:~w,cfg:~w", [Type, Reason, Type, Idx, Cfg]),
                  Name = maps:get(name, Cfg, <<>>),
                  ContentStr = ?T("开服冲刺排行榜，各种大奖等你拿！\n恭喜您在今日<div fontcolor=#7c08b2>【~ts】</div>排行中排名第<div fontcolor=#7c08b2>~w</div>名，获得了以下奖励："),
                  util:fbin(ContentStr, [Name, Idx])
          end,
    DescMsg = case Msg of
                  <<>> -> <<>>;
                  _ -> color:string(green, Msg)
              end,
    Content = <<Cnt/binary, DescMsg/binary>>,
    do_send_mail(Type, Rid, Subject, Content, Rewards).

do_send_mail(Type, Rid, Subject, Content, Rewards) ->
    {Assets, Items} = format:split_assets_items(Rewards),
    Mail = {Subject, Content, Assets, Items, util:fbin(?LS("七天排行奖励:~w"), [Type])},
    mail:send(Rid, Mail),
    ok.

%% @doc 默认关闭
default_close(Info, IsCluster) ->
    Ids = (days_rank:data_mod()):ids(IsCluster),
    EndTime = maps:get(end_time, Info, 0),
    case EndTime > 0 of
        false ->
            Info#{finish => Ids, end_time => date:unixtime()};
        _ ->
            Info#{finish => Ids}
    end.

%% @doc 提前两小时提醒结束
-spec early_warn(pos_integer()) -> ok.
early_warn(Id) ->
    Roles = ets:tab2list(role_id_index),
    Rank = case rank(Id) of
               {ok, #rank{list = List}} ->
                   List;
               _Other ->
                   []
           end,
    case (days_rank:data_mod()):get(Id) of
        Cfg when is_map(Cfg) ->
            Name = maps:get(name, Cfg, <<>>),
            do_warn(Roles, Rank, Name);
        Undef ->
            ?ERR("未知的七天排行奖励id:~w, Undef:~w", [Id, Undef]),
            ok
    end.

do_warn([], _, _) ->
    ok;
do_warn([#id_index{id = Rid} | Rest], Rank, Name) ->
    Subject = util:fbin(?T("~ts排行提醒"), [Name]),
    Content = case rank:idx(0, Rid, Rank) of
                  Idx when is_integer(Idx) andalso Idx > 0 ->
                      ContentStr1 = ?T("恭喜！您进入<div fontcolor=#7c08b2>【~ts】</div>排行第<div fontcolor=#7c08b2>~w</div>名，本榜将在<div fontcolor=#7c08b2>24</div>点结算。\n排行榜前<div fontcolor=#7c08b2>20</div>名玩家均可获得对应奖励，<div fontcolor=#7c08b2>第一名</div>玩家还可获得<div fontcolor=#7c08b2>专属称号</div>哦~~\n抓紧时间最后冲刺吧！"),
                      util:fbin(ContentStr1, [Name, Idx]);
                  _ ->
                      ContentStr2 = ?T("<div fontcolor=#7c08b2>【~ts】</div>排行将在<div fontcolor=#7c08b2>24</div>点结算。\n排行榜前<div fontcolor=#7c08b2>20</div>名玩家均可获得对应奖励，<div fontcolor=#7c08b2>第一名</div>玩家还可获得<div fontcolor=#7c08b2>专属称号</div>哦~~\n抓紧时间最后冲刺吧！"),
                      util:fbin(ContentStr2, [Name])
              end,
    Mail = {Subject, Content, [], [], util:fbin(?LS("七天排行提醒:~ts"), [Name])},
    mail:send(Rid, Mail),
    do_warn(Rest, Rank, Name);
do_warn([_ | Rest], Rank, Name) ->
    do_warn(Rest, Rank, Name).

parse_time({cluster_day, T}) ->
    case info_cluster() of
        #{start_time_zero := StartTime} when StartTime =/= 0 ->
            StartTime + (T - 1) * 86400;
        _ -> 0
    end;
parse_time({cluster_day, T, OffSet}) ->
    case info_cluster() of
        #{start_time_zero := StartTime} when StartTime =/= 0 ->
            StartTime + (T - 1) * 86400 + OffSet;
        _ -> 0
    end;
parse_time(T) ->
    date:parse_time(T).

%% 跨服排行榜开启时才做上榜处理
-spec in_rank(atom(), #role{}, pos_integer()) -> #role{}.
in_rank(recruit, Role, AddNum) ->
    case is_open_cluster() of
        true ->
            NRole = var:add_var(Role, other, ?var_other_cluster_recruit, AddNum),
            rank_listener:handle(recruit, NRole, 1),
            NRole;
        _ ->
            Role
    end;
in_rank(loss_gold, Role, AddNum) ->
    case is_open_cluster() of
        true ->
            NRole = var:add_var(Role, other, ?var_other_cluster_loss_gold, AddNum),
            rank_listener:handle(loss_gold, NRole, 1),
            NRole;
        _ ->
            case is_open() of
                true ->
                    NRole = var:add_var(Role, other, ?var_other_cluster_loss_gold, AddNum),
                    rank_listener:handle(loss_gold, NRole, 1),
                    NRole;
                _ ->
                    Role
            end
    end;
in_rank(divination, Role, AddNum) ->
    case is_open_cluster() of
        true ->
            NRole = var:add_var(Role, other, ?var_other_cluster_divination, AddNum),
            rank_listener:handle(divination, NRole, 1),
            NRole;
        _ ->
            Role
    end;
in_rank(_, Role, _) ->
    Role.
