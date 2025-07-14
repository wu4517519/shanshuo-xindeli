%%----------------------------------------------------
%% 角色进程内使用的限时录像处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(role_replay_timer).
-export([
    add_timer_replay/4
    ,apply_out_time/1
    ,del_all_timer_replay/1
]).
-include("common.hrl").
-include("role.hrl").
-include("timer.hrl").

%% @doc 增加一个限时录像 (仅在角色进程使用)
-spec add_timer_replay(#role{}, integer(), integer(), integer()) -> #role{}.
add_timer_replay(Role, ReplayId, OutTime, CombatType) ->
    Now = date:unixtime(),
    DelTime = Now + OutTime,
    combat_replay_mgr:acc_replay_reference(ReplayId),
    case get('role_replay_timer') of
        L = [_ | _] ->
            case lists:keydelete(CombatType, 1, L) of
                {ReplayIdT, _, _} ->
                    combat_replay_mgr:dec_replay_reference(ReplayIdT);
                _ ->
                   skip
            end,
            put('role_replay_timer', lists:keystore(CombatType, 1, L, {CombatType, ReplayId, DelTime})),
            Role;
        _ ->
            put('role_replay_timer', [{CombatType, ReplayId, DelTime}]),
            Timer = #timer{id = role_replay_timer, timeout = OutTime * 1000, times = 1, m = ?MODULE, f = apply_out_time, a = []},
            NewRole = role_timer:set(Timer, Role),
            NewRole
    end.

%% @doc 超时处理
-spec apply_out_time(#role{}) -> {ok, #role{}}.
apply_out_time(Role) ->
    Now = date:unixtime(),
    L = util:get('role_replay_timer', []),
    DelL = [ReplayId || {_CombatType, ReplayId, DelTime} <- L, DelTime =< Now],
    combat_replay_mgr:dec_replay_reference(DelL),
    NewL = [{CombatType, ReplayId, DelTime} || {CombatType, ReplayId, DelTime} <- L, not lists:member(ReplayId, DelL)],
    put('role_replay_timer', NewL),
    case lists:keysort(3, NewL) of
        [{_CombatTypeT, _ReplayIdT, DelTimeT} | _] ->
            OutTime = max(1, DelTimeT - Now),
            Timer = #timer{id = role_replay_timer, timeout = OutTime * 1000, times = 1, m = ?MODULE, f = apply_out_time, a = []},
            NewRole = role_timer:set(Timer, Role),
            {ok, NewRole};
        _ ->
            {ok, Role}
    end.

%% @doc 删除所有临时录像
-spec del_all_timer_replay(#role{}) -> {ok, #role{}}.
del_all_timer_replay(Role) ->
    L = util:get('role_replay_timer', []),
    DelL = [ReplayId || {_CombatType, ReplayId, _DelTime} <- L],
    combat_replay_mgr:dec_replay_reference(DelL),
    put('role_replay_timer', []),
    {ok, Role}.

