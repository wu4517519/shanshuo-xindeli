%%----------------------------------------------------
%% 单位进程
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(unit).
-behaviour(gen_fsm).
-export([
        create/2
        ,stop/1
        ,stop/2
        ,sync_stop/1
        ,sync_stop/2
        ,enter/4
        ,name/1
        ,combat_start/1
        ,combat_end/2
    ]
).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([defense/2, combat/2]).
-include("common.hrl").
-include("unit.hrl").
-include("condition.hrl").
-include("role.hrl").
-include("pos.hrl").
-include("combat.hrl").

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% @doc 创建多个单位进程(ID必须配置成自动生成，如果关心ID则需自行处理多个单位的创建)
-spec create(NpcId, #unit{}) -> {ok, #unit{}} | {error, term()} when
    NpcId :: {pos_integer(), pos_integer()}.
create({BattleId, Id}, Unit = #unit{name = Name}) ->
    case unit_mgr:info({BattleId, Id}) of
        {ok, _U} ->
            ?ERR("战场[~w]创建单位[~ts]ID[~w]重复的错误", [BattleId, Name, Id]),
            {error, repeat};
        _ ->
            U = Unit#unit{id = {BattleId, Id}},
            case gen_fsm:start_link(?MODULE, [U], []) of
                {ok, Pid} -> {ok, U#unit{pid = Pid}};
                _Err ->
                    ?ERR("战场[~w]创建单位[~ts]ID[~w]失败：~w", [BattleId, Name, Id, _Err]),
                    {error, wrong}
            end
    end.

%% @doc 获取单位的名字
-spec name(pos_integer()) -> bitstring().
name(BaseId) ->
    case unit_data:get(BaseId) of
        #unit_data{name = Name} -> Name;
        _ -> "未知生物"
    end.

%% @doc 根据pid()移除指定的单位
stop(UnitId = {_BattleId, _Id}) ->
    case unit_mgr:info(UnitId) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) -> stop(Pid);
        _ -> ok
    end;
stop(Pid) when is_pid(Pid)->
    Pid ! stop,
    ok;
stop(_P) ->
    ?ERR("不支持的终止类型:~w",[_P]),
    ok.

%% @doc 根据id移除指定的单位
stop(BattleId, Id) ->
    case unit_mgr:info({BattleId, Id}) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) -> stop(Pid);
        _ -> ok
    end.

%% @doc 同步删除指定单位
sync_stop(UnitId = {_BattleId, _Id}) ->
    case unit_mgr:info(UnitId) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) -> sync_stop(Pid);
        _ -> {error, null_unit} 
    end;
sync_stop(Pid) when is_pid(Pid) ->
    case catch gen_fsm:sync_send_all_state_event(Pid, sync_stop) of
        {'EXIT', {timeout, _}} -> {error, timeout};
        {'EXIT', {noproc, _}} -> {error, noproc};
        {'EXIT', {normal, _}} -> {error, exit};
        {'EXIT', _Call_Err} -> {error, _Call_Err};
        _Call_Return -> _Call_Return
    end;
sync_stop(_P) ->
    ?ERR("不支持的终止类型:~w",[_P]),
    {error, error_type}.

sync_stop(BattleId, Id) ->
    case unit_mgr:info({BattleId, Id}) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) -> sync_stop(Pid);
        _ -> {error, null_unit}
    end.

%% @doc 进入指定地图坐标
-spec enter(pid(), pos_integer(), pos_integer(), pos_integer()) -> ok.
enter(UnitPid, MapId, X, Y) ->
    UnitPid ! {enter, MapId, X, Y},
    ok.


%% @doc 战斗同步调用
%% <div> 注意
%% 独占单位收到战斗调用，有2种情况：
%%  1、被动攻击，无须特殊处理
%%  2、主动攻击(单位进程会先进入combat这个状态，但是Status会等待战斗发起这个调用才会成功设置，如果战斗最终发起失败，需要通知失败回滚)
%% 非独占单位收到战斗发起调用，无须特殊处理
%% </div>
-spec combat_start(tuple()) -> ok | {error, bitstring()}.
combat_start(#combat{ext_args = ExtArgs = [_ | _]}) ->
    case lists:keyfind(unit, 1, ExtArgs) of
        {unit, {_Id, UnitPid, _BaseId}} when is_pid(UnitPid) ->
            case catch gen_fsm:sync_send_all_state_event(UnitPid, {combat_start, self()}) of
                {'EXIT', {timeout, _}} -> {false, ?T("操作超时")};
                {'EXIT', {noproc, _}} -> {false, ?T("单位已被击杀")};
                {'EXIT', _Reason} -> {false, "单位进入战斗失败"};
                Rtn -> Rtn
            end;
        _ ->
            ok
    end;
combat_start(_) -> ok.

%%%% @doc 传递战斗信息
-spec combat_end(#combat{}, a_win|b_win) -> ok.
combat_end(#combat{ext_args = ExtArgs = [_ | _], combat_roles = CombatRoles}, Result) ->
    case lists:keyfind(unit, 1, ExtArgs) of
        {unit, {_Id, UnitPid, _BaseId}} when is_pid(UnitPid) ->
            UnitPid ! {combat_end, self(), Result, CombatRoles};
        _ ->
            ok
    end;
combat_end(_Combat, _Result) ->
    ok.

%%----------------------------------------------------
%% 内部处理
%%----------------------------------------------------

init([Unit = #unit{type = _Type, name = Name, pos = Pos = #pos{map_id = MapId}}])->
    Ts = date:now(),
    State = Unit#unit{pid = self(), ts = Ts},
    {ok, MapUnit} = unit_convert:to(map_unit, State),
    case map:unit_enter(MapId, MapUnit) of
        {ok, MapBaseId, MapPid, GridPid} ->
            process_flag(trap_exit, true),
            N = State#unit{pos = Pos#pos{map_pid = MapPid, map_bid = MapBaseId, map_grid_pid = GridPid, srv_id = sys_env:get(server_id)}, ts = date:now(), timeout = 86400000, def_status = defense},
            sync(N), %% 同步在线信息
            {ok, defense, N, 86400000};
        error ->
            ?ERR("单位[~ts]尝试进入不存在的地图: ~w", [Name, MapId]),
            {stop, normal, State}
    end.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).


%% 战斗同步访问
handle_sync_event({combat_start, _CombatPid}, _From, StateName, State = #unit{disabled = Disabled})
when Disabled =/= <<>> ->
    %% 单位被禁止，返回失败
    continue(StateName, {false, Disabled}, State);
handle_sync_event({combat_start, _CombatPid}, _From, StateName, State = #unit{id = _Id, lock = ?false}) ->
    ?DEBUG("非独占单位[~w]收到战斗开始信息，不进入战斗状态", [_Id]),
    continue(StateName, ok, State);
handle_sync_event({combat_start, CombatPid}, _From, _StateName, State = #unit{status = ?status_normal, base_id = _BaseId, type = _Type}) ->
    ?DEBUG("独占单位[~w]战斗“等待状态”收到开始信息，允许进入战斗", [_BaseId]),
    link(CombatPid),
    NewS = State#unit{status = ?status_combat, combat_pid = CombatPid, ts = date:now(), timeout = 10000},
    sync(NewS),
    map:unit_update(NewS),
    continue(combat, ok, NewS);
handle_sync_event({combat_start, _CombatPid}, _From, _StateName, State) ->
    continue(combat, {false, ?T("单位正在战斗中")}, State);

handle_sync_event(_Event, _From, StateName, State) ->
    continue(StateName, false, State).

%% ================= 战斗失败 ====================
handle_info({combat_end, CombatPid, a_win, _CombatRoles}, combat, State = #unit{combat_pid = CombatPid}) ->
    %% 独占单位战斗赢了
    ?INFO("独占单位[~w]收到战斗结束的胜利消息，正常退出", [State#unit.base_id]),
    NewS = State#unit{status = ?status_normal, combat_pid = 0},
    {stop, normal, NewS};
%% =========== 战斗胜利 ================
handle_info({combat_end, CombatPid, b_win, _CombatRoles}, combat, State = #unit{combat_pid = CombatPid, base_id = _BaseId}) ->
    ?INFO("单位[~w]收到发起战斗失败信息，修改战斗状态", [_BaseId]),
    NewS = State#unit{status = ?status_normal, combat_pid = 0},
    map:unit_update(NewS),
    sync(NewS),
    next_order(combat, NewS);
handle_info({combat_end, CombatPid, cancel, _CombatRoles}, combat, State = #unit{combat_pid = CombatPid}) ->
    %% 独占单位战斗赢了
    ?INFO("独占单位[~w]收到战斗取消消息，正常退出", [State#unit.base_id]),
    NewS = State#unit{status = ?status_normal, combat_pid = 0},
    map:unit_update(NewS),
    sync(NewS),
    next_order(combat, NewS);
%% ========== 其它 ==================
handle_info({combat_end, _CombatPid, _Result, _CombatRoles}, StateName, State) ->
    continue(StateName, State);

%% 战斗进程异常退出，协助处理收尾工作
handle_info({'EXIT', Pid, _Why}, combat, State = #unit{combat_pid = Pid, status = ?status_combat}) ->
    NewS = State#unit{status = ?status_normal, combat_pid = 0},
    map:unit_update(NewS),
    sync(NewS),
    unlink(Pid),
    next_order(combat, NewS);

handle_info(_Info, StateName, State = #unit{name = _Name}) ->
    ?DEBUG("单位[~ts]在状态[~w]收到无效的外部消息：~w", [_Name, StateName, _Info]),
    continue(StateName, State).

terminate(_Reason, _StateName, #unit{id = UnitId, name = _Name, pos = #pos{map_pid = MapPid}}) ->
    map:unit_leave(MapPid, UnitId),
    catch ets:delete(unit_info, UnitId),
    ?DEBUG("单位[~ts]进程退出", [_Name]),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.

%% ----------------------------------------------------
%% 状态处理
%% ----------------------------------------------------
defense(timeout, State) ->
    continue(defense, State#unit{ts = date:now()});
defense(_Any, State = #unit{name = _Name}) ->
    ?DEBUG("单位[~ts]在防御状态下收到无效消息: ~w", [_Name, _Any]),
    continue(defense, State).

%% 战斗状态中定时检测
combat(timeout, State = #unit{id = UnitId, base_id = BaseId, combat_pid = CombatPid}) ->
    case util:is_process_alive(CombatPid) of
        false ->
            ?ERR("单位[ID:~w BASE:~w]检测战斗进程发现异常，自动返回正常状态，进入下个指令", [UnitId, BaseId]),
            NewS = State#unit{status = ?status_normal, combat_pid = 0, ts = date:now()},
            map:unit_update(NewS),
            sync(NewS),
            next_order(combat, NewS);
        true ->
            continue(combat, State#unit{ts = date:now()})
    end;
combat(_Any, State = #unit{name = _Name}) ->
    ?DEBUG("单位[~ts]在战斗状态下收到无效消息: ~w", [_Name, _Any]),
    continue(combat, State).

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 继续下一个状态
continue(StateName, State = #unit{ts = Ts, timeout = Timeout}) ->
    {next_state, StateName, State, date:time_left(Timeout, Ts)}.

continue(StateName, Reply, State = #unit{ts = Ts, timeout = Timeout}) ->
    {reply, Reply, StateName, State, date:time_left(Timeout, Ts)}.

%% 同步在线信息
sync(State) ->
    catch ets:insert(unit_info, State).

next_order(_StateName, State = #unit{def_status = DefStatus}) ->
    %% 没有下个指令则进入默认状态
    continue(DefStatus, State#unit{ts = date:now(), timeout = 86400000}).
