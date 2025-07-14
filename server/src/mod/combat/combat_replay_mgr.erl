%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 20. 六月 2017 17:22
%%%-------------------------------------------------------------------
-module(combat_replay_mgr).


-behaviour(gen_server).

%% API
-export([start_link/0]).

%% gen_server callbacks
-export([init/1,
    handle_call/3,
    handle_cast/2,
    handle_info/2,
    terminate/2,
    code_change/3]).

-export([info/1, save_replay/2, get_replay/1, delete_replay_from_db/1, delete_cluster_replay_from_db/1]).
-export([acc_replay_reference/1, dec_replay_reference/1, dec_cluster_replay_reference/1, replay_info_tab/1, replay_stat_tab/1]).
-export([save_replay_info/1]).
-export([save_chare_replay/1]).
-record(state, {next_replay_id, clock = 0, check_replay_id, cache_idx = 1}).

-include_lib("stdlib/include/ms_transform.hrl").

-include("combat_replay.hrl").
-include("common.hrl").
-include("combat.hrl").
-include("replay_hall.hrl").
-include("cluster_dynamic_group.hrl").

-define(REPLAY_TIMEOUT, 30).   %% 在ets存在30分钟
-define(REPLAY_CHARE_TIMEOUT, 180).     %% 缓存分享录像时间180分
-define(REPLAY_CHARE_NUM, 80).         %% 缓存分享录像条件
%%%===================================================================
%%% API
%%%===================================================================

%%--------------------------------------------------------------------
%% @doc
%% Starts the server
%%
%% @end
%%--------------------------------------------------------------------
-spec(start_link() ->
    {ok, Pid :: pid()} | ignore | {error, Reason :: term()}).
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

save_replay(CombatReplay, NextId) ->
    info({save_replay, CombatReplay, NextId}).

save_chare_replay(ReplayId) ->
    case get({combat_replay, ReplayId}) of 
        CombatReplay = #combat_replay{} ->
            info({save_chare_replay, ReplayId, CombatReplay}),
            true;
        _ -> 
            ets:member(ets_chare_replay, ReplayId)
    end.

-spec get_replay(integer()) -> none | #combat_replay{}.
get_replay(0) ->
    case get(last_combat_replay) of 
        {CombatType, Replay} -> #combat_replay{combat_type = CombatType, combat_plays = Replay};
        _ -> none
    end;
get_replay(ReplayId) ->
    case get({combat_replay, ReplayId}) of 
        CombatReplay = #combat_replay{} ->
            CombatReplay;
        _ ->
            case ets:lookup(ets_combat_replay, ReplayId) of
                [{ReplayId, CombatReplay, _Clock}] ->
                    CombatReplay;
                [] ->
                    case ets:lookup(ets_chare_replay, ReplayId) of
                        [{ReplayId, CombatReplay, _Time}] ->
                            CombatReplay;
                        [] ->
                            case get_replay_from_db(ReplayId) of
                                CombatReplay = #combat_replay{} ->
                                    info({get_replay_from_db, {ReplayId, CombatReplay}}),
                                    CombatReplay;
                                none -> none;
                                _Err ->
                                    ?ERR("select replay_id ~w from db error ~w",[ReplayId, _Err]),
                                    none
                            end
                    end
            end
    end.

%% @doc 增加录像使用引用(每个保存录像ID的地方都需要调用一次)
-spec acc_replay_reference(pos_integer()) -> ok.
acc_replay_reference({ReplayId, SrvId}) when is_integer(ReplayId) ->
    cluster_lib:cast(SrvId, ?MODULE, acc_replay_reference, [ReplayId]);
acc_replay_reference(ReplayId) when is_integer(ReplayId) ->
    ?MODULE ! {acc_replay_reference, ReplayId}.

%% @doc 扣除录像使用引用
-spec dec_replay_reference(pos_integer()) -> ok.
dec_replay_reference(ReplayId) when is_integer(ReplayId) ->
    ?MODULE ! {dec_replay_reference, ReplayId};
dec_replay_reference({ReplayId, SrvId}) when is_integer(ReplayId) ->
    cluster_lib:cast(SrvId, ?MODULE, dec_replay_reference, [ReplayId]);
dec_replay_reference([ReplayId | Other]) ->
    dec_replay_reference(ReplayId),
    dec_replay_reference(Other);
dec_replay_reference(_) -> ok.

%% 跨服扣除录像引用
dec_cluster_replay_reference({ReplayId, SrvId}) when is_integer(ReplayId) ->
    ?MODULE ! {dec_cluster_replay_reference, ReplayId, SrvId};
dec_cluster_replay_reference(_) -> ok.

%% 获取录像信息表
replay_info_tab(1) -> replay_info_1;
replay_info_tab(2) -> replay_info_2;
replay_info_tab(N) when is_integer(N) andalso N > 2 -> replay_info_tab(N rem 2 + 1);
replay_info_tab(_) -> replay_info_1.

%% 获取录像统计信息表
replay_stat_tab({Id,_}) -> 
    replay_stat_tab(Id);
replay_stat_tab(1) -> replay_stat_1;
replay_stat_tab(2) -> replay_stat_2;
replay_stat_tab(3) -> replay_stat_3;
replay_stat_tab(N) when is_integer(N) andalso N > 3 -> replay_stat_tab(N rem 3 + 1);
replay_stat_tab(_) -> replay_stat_1.

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Initializes the server
%%
%% @spec init(Args) -> {ok, State} |
%%                     {ok, State, Timeout} |
%%                     ignore |
%%                     {stop, Reason}
%% @end
%%--------------------------------------------------------------------
-spec(init(Args :: term()) ->
    {ok, State :: #state{}} | {ok, State :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term()} | ignore).
init([]) ->
    ets:new(ets_chare_replay, [set, named_table, public, {keypos, 1}]),
    ets:new(ets_combat_replay, [set, named_table, public, {keypos, 1}]),
    ets:new(ets_combat_replay_dirty, [set, named_table, public, {keypos, 1}]),
    dets:open_file(combat_replay_reference, [{file, "./dets/combat_replay_reference.dets"}, {keypos, 1}, {type, set}]),
    ets:new(combat_replay_reference, [set, named_table, public, {keypos, 1}]),
    %% dets:to_ets(combat_replay_reference, combat_replay_reference),
    d_ets_lib:new_d_ets(replay_info_1, "dets/replay_info_1.dets", #replay_info.id, set),
    %% d_ets_lib:load_dets_to_ets(replay_info_1, undefined),
    d_ets_lib:new_d_ets(replay_info_2, "dets/replay_info_2.dets", #replay_info.id, set),
    %% d_ets_lib:load_dets_to_ets(replay_info_2, undefined),
    dets:open_file(replay_stat_1, [{file, "./dets/replay_stat_1.dets"}, {keypos, #replay_stat.id}, {type, set}]),
    dets:open_file(replay_stat_2, [{file, "./dets/replay_stat_2.dets"}, {keypos, #replay_stat.id}, {type, set}]),
    dets:open_file(replay_stat_3, [{file, "./dets/replay_stat_3.dets"}, {keypos, #replay_stat.id}, {type, set}]),
    prepare_sql(),
    NextId = init_next_replay_id(),
    case sys_env:get(replay_new_mode_id) of 
        undefined -> sys_env:save(replay_new_mode_id, NextId);
        _ -> skip 
    end,
    sys_env:set(replay_next_id, NextId),
    process_flag(trap_exit, true),
    erlang:send_after(?minu_ms(1), self(), clock),
    ?INFO("启动完成"),
    {ok, #state{next_replay_id = NextId, check_replay_id = NextId}}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling call messages
%%
%% @end
%%--------------------------------------------------------------------
-spec(handle_call(Request :: term(), From :: {pid(), Tag :: term()},
    State :: #state{}) ->
    {reply, Reply :: term(), NewState :: #state{}} |
    {reply, Reply :: term(), NewState :: #state{}, timeout() | hibernate} |
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), Reply :: term(), NewState :: #state{}} |
    {stop, Reason :: term(), NewState :: #state{}}).

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling cast messages
%%
%% @end
%%--------------------------------------------------------------------
-spec(handle_cast(Request :: term(), State :: #state{}) ->
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), NewState :: #state{}}).

handle_cast(_Request, State) ->
    {noreply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Handling all non call/cast messages
%%
%% @spec handle_info(Info, State) -> {noreply, State} |
%%                                   {noreply, State, Timeout} |
%%                                   {stop, Reason, State}
%% @end
%%--------------------------------------------------------------------
-spec(handle_info(Info :: timeout() | term(), State :: #state{}) ->
    {noreply, NewState :: #state{}} |
    {noreply, NewState :: #state{}, timeout() | hibernate} |
    {stop, Reason :: term(), NewState :: #state{}}).
handle_info({get_replay_from_db, {ReplayId, CombatReplay}}, State = #state{clock = Clock}) when is_record(CombatReplay, combat_replay)->
    ets:insert(ets_combat_replay, {ReplayId, CombatReplay, Clock}),
    {noreply, State};

handle_info({save_replay, CombatReplay = #combat_replay{combat_type = CombatType}, NextId}, State = #state{clock = Clock})  ->
    ets:insert(combat_replay_reference, {NextId, 0, {CombatType, date:unixtime()}}),
    ets:insert(ets_combat_replay, {NextId, CombatReplay, Clock}),
    spawn(fun() -> replay_hall_mgr:save(NextId, CombatReplay) end),
    erlang:send_after(30000, self(), {save_replay_check, NextId}),
    {noreply, State#state{next_replay_id = NextId + 1}};

handle_info(clock, State = #state{clock = Clock, next_replay_id = NextId}) ->
    case erase(save_last_replay_id) of 
        undefined -> skip;
        _ -> sys_env:save(combat_replay_max_id, NextId) 
    end,
    ets:select_delete(ets_chare_replay, [{{'_','_','$1'},[{'<','$1',Clock - ?REPLAY_CHARE_TIMEOUT}],[true]}]),
    ets:select_delete(ets_combat_replay, [{{'_','_','$1'},[{'<','$1',Clock - ?REPLAY_TIMEOUT}],[true]}]),
    ToDB = ets:select(ets_combat_replay_dirty, ets:fun2ms(fun({ReplayId, _CombatReplay, C}) when C < Clock - 3 -> ReplayId end)),
    spawn(fun() -> [begin
                        case ets:lookup(ets_combat_replay_dirty, ReplayId) of
                            [] -> ok;
                            [{ReplayId, CombatReplay, _C}] ->
                                catch save_replay_to_db(ReplayId, CombatReplay),
                                ets:delete(ets_combat_replay_dirty, ReplayId)
                        end
                end || ReplayId <- ToDB] end),

    erlang:send_after(?minu_ms(1), self(), clock),
    {noreply, State#state{clock = Clock + 1}};

%% 保存录像
handle_info({save_replay_check}, State = #state{check_replay_id = ReplayId}) ->
    do_save_replay_check(ReplayId),
    {noreply, State#state{check_replay_id = ReplayId + 1}};
handle_info({save_replay_check, ReplayId1}, State = #state{check_replay_id = ReplayId}) ->
    do_save_replay_check(ReplayId1),
    {noreply, State#state{check_replay_id = max(ReplayId, ReplayId1) + 1}};

%% @doc 增加引用
handle_info({acc_replay_reference, ReplayId}, State) ->
    case load_combat_replay_reference(ReplayId) of 
        true -> catch ets:update_counter(combat_replay_reference, ReplayId, {2, 1});
        _ -> pass 
    end,
    {noreply, State};

%% 减少引用
handle_info({dec_replay_reference, ReplayId}, State) ->
    case load_combat_replay_reference(ReplayId) of 
        true ->
            case catch ets:update_counter(combat_replay_reference, ReplayId, {2, -1}) of 
                0 -> 
                    ?DEBUG("录像引用为0，删除录像引用:~w", [ReplayId]),
                    case put(del_replay_list, [ReplayId | util:get(del_replay_list, [])]) of 
                        [_ | _] -> pass;
                        _ ->
                            util:set_ms_timer(del_replay_timer, util:rand(10, 200), del_replay)
                    end;
                _ -> ok 
            end;
        _ -> pass
    end,
    {noreply, State};

%% 删除指定一个录像
handle_info(del_replay, State) ->
    case util:get(del_replay_list, []) of
        [ReplayId | T] ->
            put(del_replay_list, T),
            do_del_replay(ReplayId),
            util:set_ms_timer(del_replay_timer, util:rand(10, 200), del_replay);
        _ -> skip
    end,
    {noreply, State};

%% 减少引用
handle_info({dec_cluster_replay_reference, ReplayId, SrvId}, State) ->
    case load_combat_replay_reference(ReplayId) of 
        true ->
            case catch ets:update_counter(combat_replay_reference, ReplayId, {2, -1}) of
                0 ->
                    ?DEBUG("录像引用为0，跨服删除录像引用:~w", [ReplayId]),
                    case put(del_cluster_replay_list, [{SrvId, ReplayId} | util:get(del_cluster_replay_list, [])]) of 
                        [_ | _] -> pass;
                        _ ->
                            util:set_ms_timer(del_cluster_replay_timer, util:rand(10, 200), del_cluster_replay)
                    end;
                _ -> ok
            end;
        _ -> pass 
    end,
    {noreply, State};

%% 删除指定一个跨服录像
handle_info(del_cluster_replay, State) ->
    case util:get(del_cluster_replay_list, []) of 
        [{SrvId, ReplayId} | T] ->
            put(del_cluster_replay_list, T),
            do_del_cluster_replay(SrvId, ReplayId),
            util:set_ms_timer(del_cluster_replay_timer, util:rand(10, 200), del_cluster_replay);
        _ -> pass 
    end,
    {noreply, State};

handle_info({del_cluster_replay_info, ReplayId}, State) ->
    case put(del_cluster_replay_info_list, [ReplayId | util:get(del_cluster_replay_info_list, [])]) of 
        [_ | _] -> pass;
        _ ->
            util:set_ms_timer(del_cluster_replay_info_timer, util:rand(10,200), del_cluster_replay_info)
    end,
    {noreply, State};

handle_info(del_cluster_replay_info, State) ->
    case get(del_cluster_replay_info_list) of 
        [ReplayId | T] ->
            put(del_cluster_replay_info_list, T),
            do_del_cluster_replay_info(ReplayId),
            util:set_ms_timer(del_cluster_replay_info_timer, util:rand(10,200), del_cluster_replay_info);
        _ -> pass 
    end,
    {noreply, State};

handle_info(gm_check, State) ->
    util:set_ms_timer(del_replay_timer, util:rand(10, 200), del_replay),
    util:set_ms_timer(del_cluster_replay_timer, util:rand(10, 200), del_cluster_replay),
    util:set_ms_timer(del_cluster_replay_info_timer, util:rand(10,200), del_cluster_replay_info),
    {noreply, State};

%% 分享录像处理
handle_info({save_chare_replay, ReplayId, CombatReplay}, State = #state{cache_idx = CacheIdx, clock = Clock}) ->
    NextCacheIdx = CacheIdx rem ?REPLAY_CHARE_NUM + 1,
    ets:insert(ets_chare_replay, {ReplayId, CombatReplay, Clock}),
    case put({cache, NextCacheIdx}, ReplayId) of 
        undefined -> skip;
        OldReplayId -> 
            ?DEBUG("删除录像，限制长度:~w", [OldReplayId]),
            ets:delete(ets_chare_replay, OldReplayId)
    end,
    {noreply, State#state{cache_idx = NextCacheIdx}};

handle_info(_Info, State) ->
    {noreply, State}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% This function is called by a gen_server when it is about to
%% terminate. It should be the opposite of Module:init/1 and do any
%% necessary cleaning up. When it returns, the gen_server terminates
%% with Reason. The return value is ignored.
%%
%% @spec terminate(Reason, State) -> void()
%% @end
%%--------------------------------------------------------------------
-spec(terminate(Reason :: (normal | shutdown | {shutdown, term()} | term()),
    State :: #state{}) -> term()).
terminate(_Reason, #state{next_replay_id = MaxReplayId, check_replay_id = MinReplayId}) ->
    ?INFO("开始关闭"),
    sys_env:save(combat_replay_max_id, MaxReplayId),
    check_save_replay(MinReplayId, MaxReplayId),
    dets:insert(combat_replay_reference, ets:tab2list(combat_replay_reference)),
    [catch save_replay_to_db(ReplayId, CombatReplay)
        || {ReplayId, CombatReplay, _C} <- ets:tab2list(ets_combat_replay_dirty)],
    [save_replay_info(I) || I <- ets:tab2list(replay_info_1)],
    [save_replay_info(I) || I <- ets:tab2list(replay_info_2)],
    [do_del_replay(ReplayId) || ReplayId <- util:get(del_replay_list, [])],
    [do_del_cluster_replay(SrvId, ReplayId) || {SrvId, ReplayId} <- util:get(del_cluster_replay_list, [])],
    [do_del_cluster_replay_info(ReplayId) || ReplayId <- util:get(del_cluster_replay_info_list, [])],
    ?INFO("关闭完成"),
    ok.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Convert process state when code is changed
%%
%% @spec code_change(OldVsn, State, Extra) -> {ok, NewState}
%% @end
%%--------------------------------------------------------------------
-spec(code_change(OldVsn :: term() | {down, term()}, State :: #state{},
    Extra :: term()) ->
    {ok, NewState :: #state{}} | {error, Reason :: term()}).
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

save_replay_info(#replay_info{id = ReplayId, like = Like, share = Share, play = Play, collect = Collect}) ->
    %% replay_hall_file:save_replay_info(D),
    catch dets:insert(replay_stat_tab(ReplayId), #replay_stat{id = ReplayId, like = Like, share = Share, play = Play, collect = Collect});
save_replay_info(_D) ->
    ok.

%% 录像检查保存
check_save_replay(MinReplayId, MaxReplayId) when MinReplayId < MaxReplayId ->
    do_save_replay_check(MinReplayId),
    check_save_replay(MinReplayId + 1, MaxReplayId);
check_save_replay(_, _) -> ok.
do_save_replay_check(ReplayId) ->
    case ets:lookup(combat_replay_reference, ReplayId) of
        [{ReplayId, N, Data}] when N > 0 -> %% 存在引用 需要保存
            case ets:lookup(ets_combat_replay, ReplayId) of
                [{ReplayId, CombatReplay, Clock}] ->
                    ?DEBUG("录像被引用~w, n:~w", [ReplayId, N]),
                    put(save_last_replay_id, ReplayId),
                    ets:insert(ets_combat_replay_dirty, {ReplayId, CombatReplay, Clock});
                [] ->
                    ?ERR("录像缓存查找不到了:~w ~w", [ReplayId, Data]),
                    ets:delete(combat_replay_reference, ReplayId);
                _ -> skip 
            end;
        _ -> %% 引用不存在 不作保存处理
            ?DEBUG("录像没有被引用~w", [ReplayId]),
            ets:delete(combat_replay_reference, ReplayId) 
    end.

save_replay_to_db(NextId, CombatReplay = #combat_replay{combat_type = _CombatType, combat_plays = _CombatPlays}) ->
    replay_hall_file:save_combat_replay(NextId, CombatReplay).
    %% CTime = date:unixtime(),
    %% case db:execute(insert_combat_replay, [NextId, CombatType, CTime, util:term_to_base_binary(CombatPlays)]) of
    %%     {ok, _} ->
    %%         ?DEBUG("保存录像信息Id:~w", [NextId]),
    %%         ok;
    %%     Err ->
    %%         ?ERR("保存战斗录像错误id:~w,Info:~w, Err:~w", [NextId, CombatType, Err]),
    %%         ok
    %% end.

get_replay_from_db(ReplayId) ->
    case replay_hall_file:load_combat_replay(ReplayId) of
        {ok, CombatType, PlayBin} ->
            #combat_replay{combat_type = CombatType, combat_plays = PlayBin};
        _ ->
            case db:get_row(select_combat_replay, [ReplayId]) of
                {ok, [ReplayId, CombatType, _CreateTime, PlaysBinary]} ->
                    #combat_replay{combat_type = CombatType, combat_plays = util:binary_to_term(PlaysBinary)};
                _ ->
                    none
            end 
    end.

%% @doc 从数据库删除录像
delete_replay_from_db(ReplayId) ->
    Tab = replay_info_tab(ReplayId),
    ets:delete(Tab, ReplayId),
    dets:delete(Tab, ReplayId),
    catch dets:delete(replay_stat_tab(ReplayId), ReplayId),
    replay_hall_file:del_replay_info(ReplayId),
    case replay_hall_file:del_combat_replay(ReplayId) of 
        ok -> skip;
        _ ->
            ?DEBUG("从数据库删除录像Id:~w", [ReplayId]),
            case catch db:execute(delete_combat_replay, [ReplayId]) of
                {ok, _} ->
                    ok;
                Err ->
                    ?ERR("无法删除录像ReplayId:~w, Err:~w", [ReplayId, Err]),
                    ok
            end 
    end.

%% @doc 从数据库删除录像(replay_info在另一个方法里调用每个服删除)
delete_cluster_replay_from_db(ReplayId) ->
    case replay_hall_file:del_combat_replay(ReplayId) of
        ok -> skip;
        _ ->
            ?DEBUG("从数据库删除录像Id:~w", [ReplayId]),
            case catch db:execute(delete_combat_replay, [ReplayId]) of
                {ok, _} ->
                    ok;
                Err ->
                    ?ERR("无法删除录像ReplayId:~w, Err:~w", [ReplayId, Err]),
                    ok
            end
    end.

init_next_replay_id() ->
    MaxId1 = sys_env:get(combat_replay_max_id, 1),
    Sql = "select max(replay_id) from mod_combat_replay",
    case db:get_row(Sql) of
        {ok, [MaxId]} when is_integer(MaxId)->
            max(MaxId + 1, MaxId1);
        _ -> MaxId1
    end.

prepare_sql() ->
    InsertSql = "insert into mod_combat_replay "
        "(`replay_id`, `combat_type`, `create_time`, `combat_plays`) "
        "values(?,?,?,?)",
    db:prepare(insert_combat_replay, InsertSql),
    SelectSql = "select `replay_id`, `combat_type`, `create_time`, `combat_plays` from mod_combat_replay where replay_id = ?",
    db:prepare(select_combat_replay, SelectSql),
    DeleteSql = "delete from mod_combat_replay where replay_id = ?",
    db:prepare(delete_combat_replay, DeleteSql),
    ok.

load_combat_replay_reference(ReplayId) ->
    case ets:member(combat_replay_reference, ReplayId) of
        true -> true;
        false ->
            case dets:lookup(combat_replay_reference, ReplayId) of 
                [{ReplayId, N, Data}] ->
                    ets:insert(combat_replay_reference, {ReplayId, N, Data}),
                    true;
                _ ->
                    false 
            end 
    end.

%% 删除指定一个录像
do_del_replay(ReplayId) ->
    ?DEBUG("录像引用为0，删除录像引用:~w", [ReplayId]),
    ets:delete(combat_replay_reference, ReplayId),
    dets:delete(combat_replay_reference, ReplayId),
    ets:delete(ets_combat_replay_dirty, ReplayId),
    ?DEBUG("删除录像:~w", [ReplayId]),
    spawn(fun() -> delete_replay_from_db(ReplayId) end).

%% 删除一个跨服录像
do_del_cluster_replay(SrvId, ReplayId) ->
    ets:delete(combat_replay_reference, ReplayId),
    dets:delete(combat_replay_reference, ReplayId),
    ?DEBUG("删除录像:~w", [ReplayId]),
    %% ets:delete(ets_combat_replay, ReplayId),
    ets:delete(ets_combat_replay_dirty, ReplayId),
    spawn(fun() -> 
                  delete_cluster_replay_from_db(ReplayId),
                  cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, info, [{del_cluster_replay_info, {ReplayId,SrvId}}])
          end).

%% 删除录像
do_del_cluster_replay_info(ReplayId) ->
    Tab = replay_info_tab(ReplayId),
    ets:delete(Tab, ReplayId),
    spawn(fun() ->
                  dets:delete(Tab, ReplayId),
                  catch dets:delete(replay_stat_tab(ReplayId), ReplayId),
                  replay_hall_file:del_replay_info(ReplayId) 
          end).
