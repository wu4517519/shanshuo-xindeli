%%----------------------------------------------------
%% 角色事件触发器
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(role_trigger).
-export([
        add/2
        ,del/2
        ,del_type/2
        ,fire/2
        ,gm_fire/2
        ,async_fire/3
        ,async_fire/2
        ,delay_fire/2

        ,do_ref_trigger/0
        ,do_ref_trigger/1

        %% ,t/1
        %% ,tri/2
    ]
).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").

%% 监听所有事件列表 尽量少用
%% apply(Mod, Fun, [Evt,Role]) -> ok | {ok, #role{}}
-define(trigger_all_evts_list, [
    #trigger{label = all_evt, m = holiday_trigger, f = fire}
    ,#trigger{label = all_evt, m = rank_listener, f = fire}
]).

%%----------------------------------------------------
%% 外部接口
%%----------------------------------------------------
%% @todo gm方法,用于处理任务计算，不处理活动的触发
gm_fire(Evt, Role = #role{name = _Name, trigger = {_, List}}) ->
    case get(evt_transaction) of
        EvtTrans when is_list(EvtTrans) -> %% 事件处理
            put(evt_transaction, [Evt | EvtTrans]),
            Role;
        _ ->
            Label = element(1, Evt),
            case lists:keyfind(Label, 1, List) of
                false ->
                    Role;
                {_, Tlist} ->
                    call_trigger(lists:reverse(Tlist), Evt, Role)
            end
    end.

do_ref_trigger() ->
    role_group:apply(world, {?MODULE, do_ref_trigger, []}).
do_ref_trigger(Role = #role{trigger = {NextId, List}}) ->
    NewList = [do_ref_trigger2({Label, L}) || {Label, L} <- List],
    {ok, Role#role{trigger = {NextId, NewList}}}.
do_ref_trigger2({Label, L}) ->
    Fun = fun(T = #trigger{a = A}, Acc) ->
        case lists:keyfind(A, #trigger.a, Acc) of
            #trigger{a = [day_goals,_,_,_,_]} ->
                Acc;
            _ ->
                [T | Acc]
        end
    end,
    NewL = lists:foldl(Fun, [], lists:ukeysort(#trigger.id, L)),
    {Label, NewL}.

%% @doc 添加一个或多个触发器
-spec add(Trigger, Role) -> Rtn when
    Trigger :: #trigger{} | [#trigger{}],
    Role :: #role{},
    Rtn :: {Tid, #role{}} | {[Tid], #role{}},
    Tid :: {atom(), pos_integer()}.
add(Triggers, Role) when is_list(Triggers) ->
    add(Triggers, Role, []);
add(Trigger = #trigger{label = Label}, Role = #role{trigger = {NextId, List}}) ->
    T = Trigger#trigger{id = NextId},
    NewList = case lists:keyfind(Label, 1, List) of
        false -> [ {Label, [T]} | List ];
        {_, Tl} -> lists:keyreplace(Label, 1, List, {Label, [ T | Tl ]})
    end,
    {{Label, NextId}, Role#role{trigger = {NextId + 1, NewList}}}.
add([], Role, Ids) -> {lists:reverse(Ids), Role};
add([H | T], Role, Ids) ->
    {Id, NewRole} = add(H, Role),
    add(T, NewRole, [Id | Ids]).

%% @doc 删除一个或多个触发器
-spec del(Ids, #role{}) -> #role{} when
    Ids :: Id | [Id],
    Id :: {atom(), pos_integer()}.
del([], Role) -> Role;
del([H | T], Role) -> del(T, del(H, Role));
del({Label, Id}, Role = #role{trigger = {NextId, List}}) ->
    case lists:keyfind(Label, 1, List) of
        false -> Role;
        %% 去除空列表
        {_, []} ->
            NewList = lists:keydelete(Label, 1, List),
            Role#role{trigger = {NextId, NewList}};
        {_, Tl} ->
            NewList = case lists:keydelete(Id, #trigger.id, Tl) of
                %% 去除空列表
                [] -> lists:keydelete(Label, 1, List);
                NewTl -> lists:keyreplace(Label, 1, List, {Label, NewTl})
            end,
            Role#role{trigger = {NextId, NewList}}
    end;
del(undefined, Role = #role{}) ->
    Role;
del(Unknow, Role) ->
    ?ERR("[~ts]删除未知的触发器:~w", [Role#role.name, Unknow]),
    Role.

%% @doc 按类型删除触发器
-spec del_type(#role{}, Type::non_neg_integer()) -> #role{}.
del_type(Role = #role{trigger = {NextId, List}}, Type) ->
    List1 = [{Label, [Tri || Tri = #trigger{type = Type1} <- L, Type =/= Type1]} || {Label, L} <- List],
    NewList = [{Label, Tris} || {Label, Tris = [_ | _]} <- List1],
    Role#role{trigger = {NextId, NewList}}.

%% @doc 触发
-spec fire(Evt::tuple() | list(), Role::#role{}) -> NewRole::#role{}.
fire([], Role) ->
    Role;
fire([Evt | T], Role) ->
    NRole = fire(Evt, Role),
    fire(T, NRole);
fire(undefined, Role) ->
    ?ERR("[~ts] 触发未定义的事件stack:~w", [Role#role.name, util:get_stacktrace()]),
    Role;
fire(Evt, Role = #role{name = _Name, trigger = {_, List}}) ->
    case get(evt_transaction) of
        EvtTrans when is_list(EvtTrans) -> %% 事件处理
            put(evt_transaction, [Evt | EvtTrans]),
            Role;
        _ ->
            Label = element(1, Evt),
            {ok, Role1} = star:fire(Role, Evt),
            {ok, Role2} = home_pet_lib:fire_open(Role1, Evt),
            Role3 = sprite_hatch:fire_HandBook(Role2, Evt),
            NRole = call_trigger(?trigger_all_evts_list, Evt, Role3),
            case lists:keyfind(Label, 1, List) of
                false ->
                    NRole;
                {_, Tlist} ->
                    call_trigger(lists:reverse(Tlist), Evt, NRole)
            end
    end.

%% @doc  异步触发
-spec async_fire(pid | any(), role_id(), tuple() | list()) -> ok.
async_fire(RolePid, _RoleId, Evts) when is_pid(RolePid) ->
    async_fire(RolePid, Evts);
async_fire(_RolePid, RoleId, Evts) ->
    async_fire(RoleId, Evts).

%% @doc 异步触发
-spec async_fire(pid() | tuple(), Evts::tuple() | list()) -> ok.
async_fire({RoleId, SrvId}, Evts) ->
    case role_query:pid(by_id, RoleId, SrvId) of
        {ok, RolePid} when is_pid(RolePid) ->
            async_fire(RolePid, Evts);
        _ ->
            skip
    end;
async_fire(#role{pid = Pid}, Evts) ->
    async_fire(Pid, Evts);
async_fire(RolePid, Evts) when is_pid(RolePid) ->
    Fun = fun(Role, EvtL) ->
            NRole = fire(EvtL, Role),
            {ok, NRole}
    end,
    role:apply(async, RolePid, {Fun, [Evts]});
async_fire(RoleInfo, Evts) ->
    ?ERR("非法角色信息参数:~w, Evts:~w", [RoleInfo, Evts]),
    skip.

%% @doc 延时事件 防止频繁触发 时候段内只处理一次
-spec delay_fire(pid(), tuple()) -> ok.
delay_fire(RolePid, Evt) when is_pid(RolePid) ->
    Label = element(1, Evt),
    case put({delay_evt, Label}, Evt) of
        undefined -> %% 时间段内第一次来信息
            Fun = fun(Role) ->
                    NRole = fire(erase({delay_evt, Label}), Role),
                    {ok, NRole}
            end,
            role:apply({timer, 1500}, RolePid, {Fun});
        _ -> %% 时候段内其它次事件
            ok
    end.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% 处理触发器回调
call_trigger([], _Evt, Role) -> Role;
call_trigger([#trigger{label = Label, id = Id, m = M, f = F, a = A} | T], Evt, Role = #role{name = Name}) ->
    Rtn = if
        M =:= undefined ->
            catch erlang:apply(F, [Evt, Role] ++ A);
        true ->
            catch erlang:apply(M, F, [Evt, Role] ++ A)
    end,
    case Rtn of
        %% 保留当前触发器
        ok ->
            call_trigger(T, Evt, Role);
        %% 删除当前触发器
        remove ->
            call_trigger(T, Evt, del({Label, Id}, Role));
        %% 保留当前触发器，并返回新的角色数据
        {ok, #role{} = NewRole} ->
            call_trigger(T, Evt, NewRole);
        %% 删除当前触发器，并返回新的角色数据
        {remove, #role{} = NewRole} ->
            call_trigger(T, Evt, del({Label, Id}, NewRole));
        Err ->
            ?ERR("角色[~ts]调用[~w]触发器中的{~w, ~w, ~w}时发生异常: ~w", [Name, Label, M, F, A, Err]),
            call_trigger(T, Evt, Role)
    end.

%%----------------------------------------------------
%% 测试
%%----------------------------------------------------

%% 触发一次带一百个触发器的事件，执行时间是26微秒，性能还行
%% (center@game.dev)56> role_trigger:t(100000).
%% "fire" [total: 2620(2630)ms avg: 26.200(26.300)us]
%% "del" [total: 70(71)ms avg: 0.700(0.710)us]
%% "fire empty" [total: 20(22)ms avg: 0.200(0.220)us]
%% ========================================================================
%% fire                 =   2620.00ms [  100.00%]   2630.00ms [  100.00%]
%%                  del =     70.00ms [    2.67%]     71.00ms [    2.70%]
%%           fire empty =     20.00ms [    0.76%]     22.00ms [    0.84%]
%% ========================================================================


%% t(N) ->
%%     put(role, #role{id = 1}),
%%     M = ?MODULE,
%%     F = tri,
%%     EvtNum = 100, %% 事件种类
%%     %% Label = [evt_login, evt_logout, evt_enter_map, evt_leave_map, evt_kill_npc, evt_fight_whit_npc],
%%     util:for(1, 100 * EvtNum, fun(I) ->
%%                 {_, R} = role_trigger:add(#trigger{label = I rem EvtNum, m = M, f = F}, get(role)),
%%                 put(role, R)
%%         end
%%     ),
%%     F1 = fun(I) ->
%%             Evt = {I rem EvtNum, aaa, bbb ,ccc, ddd, eee, fff, ggg, hhh, iii, jjjjj, kkkkkkk, lllllll, mmmmmmmmmmm, ooooooooooooooooo}, %% 不同种类的事件都用这个代替
%%             R = role_trigger:fire(Evt, get(role)),
%%             put(role, R)
%%     end,
%%     F2 = fun(I) ->
%%             R = role_trigger:del({I rem EvtNum, I}, get(role)),
%%             put(role, R)
%%     end,
%%     F3 = fun(I) ->
%%             Evt = {I rem EvtNum, aaa, bbb ,ccc, ddd, eee, fff, ggg, hhh, iii, jjjjj, kkkkkkk, lllllll, mmmmmmmmmmm, ooooooooooooooooo}, %% 不同种类的事件都用这个代替
%%             R = role_trigger:fire(Evt, get(role)),
%%             put(role, R)
%%     end,
%%     ptester:run(N,
%%         [
%%             {"fire", F1}
%%             ,{"del", F2}
%%             ,{"fire empty", F3}
%%         ]
%%     ),
%%     ok.
%%
%% tri(_Evt, Role = #role{id = Id}) ->
%%     %% ?P("~p ~p~n", [Role#role.id, _Evt]),
%%     {ok, Role#role{id = Id + 1}}.
