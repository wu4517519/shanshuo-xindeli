%%----------------------------------------------------
%% 角色阵法中央服管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(c_formation_role_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([tab/1, match_tab/1, zone_id_to_match/1]).
-export([print_num/1]).
-record(state, {}).
-include("common.hrl").
-include("attr.hrl").
-include("formation_role.hrl").

-define(formation_role_dets_max, 50).
-define(formation_role_match_ets_max, 30).

print_num(tab) ->
    [?P("~w => ~w~n", [tab(Id), ets:info(tab(Id), size)]) || Id <- lists:seq(1,?formation_role_dets_max)],
    ok;
print_num(tab2) ->
    [?P("~w => ~w~n", [tab(Id), dets:info(tab(Id), size)]) || Id <- lists:seq(1,?formation_role_dets_max)],
    ok;
print_num(match_tab) ->
    [?P("~w => ~w~n", [match_tab(Id), ets:info(match_tab(Id), size)]) || Id <- lists:seq(1,?formation_role_match_ets_max)],
    ok.

zone_id_to_match(ZoneId) ->
    ZoneId div ?formation_role_zone_id_match + 1.

%% DETS
tab({Rid, _}) -> tab(Rid);
tab(1) -> c_formation_role_1;
tab(2) -> c_formation_role_2;
tab(3) -> c_formation_role_3;
tab(4) -> c_formation_role_4;
tab(5) -> c_formation_role_5;
tab(6) -> c_formation_role_6;
tab(7) -> c_formation_role_7;
tab(8) -> c_formation_role_8;
tab(9) -> c_formation_role_9;
tab(10) -> c_formation_role_10;
tab(11) -> c_formation_role_11;
tab(12) -> c_formation_role_12;
tab(13) -> c_formation_role_13;
tab(14) -> c_formation_role_14;
tab(15) -> c_formation_role_15;
tab(16) -> c_formation_role_16;
tab(17) -> c_formation_role_17;
tab(18) -> c_formation_role_18;
tab(19) -> c_formation_role_19;
tab(20) -> c_formation_role_20;
tab(21) -> c_formation_role_21;
tab(22) -> c_formation_role_22;
tab(23) -> c_formation_role_23;
tab(24) -> c_formation_role_24;
tab(25) -> c_formation_role_25;
tab(26) -> c_formation_role_26;
tab(27) -> c_formation_role_27;
tab(28) -> c_formation_role_28;
tab(29) -> c_formation_role_29;
tab(30) -> c_formation_role_30;
tab(31) -> c_formation_role_31;
tab(32) -> c_formation_role_32;
tab(33) -> c_formation_role_33;
tab(34) -> c_formation_role_34;
tab(35) -> c_formation_role_35;
tab(36) -> c_formation_role_36;
tab(37) -> c_formation_role_37;
tab(38) -> c_formation_role_38;
tab(39) -> c_formation_role_39;
tab(40) -> c_formation_role_40;
tab(41) -> c_formation_role_41;
tab(42) -> c_formation_role_42;
tab(43) -> c_formation_role_43;
tab(44) -> c_formation_role_44;
tab(45) -> c_formation_role_45;
tab(46) -> c_formation_role_46;
tab(47) -> c_formation_role_47;
tab(48) -> c_formation_role_48;
tab(49) -> c_formation_role_49;
tab(50) -> c_formation_role_50;
tab(N) when N > ?formation_role_dets_max -> tab(N rem ?formation_role_dets_max + 1).

%% DETS
match_tab(Tab) when is_atom(Tab) -> Tab;
match_tab(1) -> c_formation_role_match_1;
match_tab(2) -> c_formation_role_match_2;
match_tab(3) -> c_formation_role_match_3;
match_tab(4) -> c_formation_role_match_4;
match_tab(5) -> c_formation_role_match_5;
match_tab(6) -> c_formation_role_match_6;
match_tab(7) -> c_formation_role_match_7;
match_tab(8) -> c_formation_role_match_8;
match_tab(9) -> c_formation_role_match_9;
match_tab(10) -> c_formation_role_match_10;
match_tab(11) -> c_formation_role_match_11;
match_tab(12) -> c_formation_role_match_12;
match_tab(13) -> c_formation_role_match_13;
match_tab(14) -> c_formation_role_match_14;
match_tab(15) -> c_formation_role_match_15;
match_tab(16) -> c_formation_role_match_16;
match_tab(17) -> c_formation_role_match_17;
match_tab(18) -> c_formation_role_match_18;
match_tab(19) -> c_formation_role_match_19;
match_tab(20) -> c_formation_role_match_20;
match_tab(21) -> c_formation_role_match_21;
match_tab(22) -> c_formation_role_match_22;
match_tab(23) -> c_formation_role_match_23;
match_tab(24) -> c_formation_role_match_24;
match_tab(25) -> c_formation_role_match_25;
match_tab(26) -> c_formation_role_match_26;
match_tab(27) -> c_formation_role_match_27;
match_tab(28) -> c_formation_role_match_28;
match_tab(29) -> c_formation_role_match_29;
match_tab(30) -> c_formation_role_match_30;
match_tab(N) when N > ?formation_role_match_ets_max -> match_tab(N rem ?formation_role_match_ets_max + 1).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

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
    State = #state{},
    open_match_ets(?formation_role_match_ets_max),
    open_data_ets(?formation_role_dets_max),
    ets:new(formation_role_update, [set, named_table, public, {keypos, 1}]),
    util:set_ms_timer(save_timer, 30000, save),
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
    ?INFO("开始完成"),
    save_formation_role(?formation_role_dets_max),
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

%% 同步角色相应数据
do_handle_info({sync, R = #formation_role{id = Id, zone_id = ZoneId}}, State) ->
    ets:insert(tab(Id), R),
    ets:insert(formation_role_update, {Id}),
    ets:insert(match_tab(zone_id_to_match(ZoneId)), to_match_data(R)),
    {noreply, State};

%% 定时保存变化数据
do_handle_info(save, State) ->
    case time() of 
        {0, _, _} ->
            util:set_ms_timer(save_timer, 30000, save);
        {Hour, _, _} ->
            case ets:first(formation_role_update) of 
                {Rid,SrvId} ->
                    save_formation_role({Rid, SrvId}),
                    ets:delete(formation_role_update, {Rid, SrvId});
                _ -> skip 
            end,
            case (Hour > 1 andalso Hour < 9) orelse Hour > 21 of 
                true ->
                    util:set_ms_timer(save_timer, 100, save);
                _ ->
                    util:set_ms_timer(save_timer, 1000, save) 
            end
    end,
    {noreply, State};

%% 清空数据
do_handle_info(clear, State) ->
    ?INFO("清空所有数据"),
    ets:delete_all_objects(formation_role_update),
    [ets:delete_all_objects(match_tab(I)) || I <- lists:seq(1, ?formation_role_match_ets_max)],
    [d_ets_lib:clear_d_ets(tab(I)) || I <- lists:seq(1, ?formation_role_dets_max)],
    {noreply, State};

do_handle_info(_Info, State) ->
    {noreply, State}.

%% 启动匹配ets
open_match_ets(0) -> ok;
open_match_ets(N) ->
    TabName = match_tab(N),
    ets:new(TabName, [set, named_table, public, {keypos, #formation_role_match.id}]),
    open_match_ets(N - 1).

%% 启动数据ets
open_data_ets(0) -> ok;
open_data_ets(N) ->
    TabName = tab(N),
    d_ets_lib:new_d_ets(TabName, ?S("./dets/c_formation_role_~w.dets", [N]), #formation_role.id, set),
    d_ets_lib:load_dets_to_ets(TabName, fun(D = #formation_role{zone_id = ZoneId}) ->
         ets:insert(match_tab(zone_id_to_match(ZoneId)), to_match_data(D)),
         {ok, D}
    end),
    ?INFO("数据加载:~w === ~w", [tab(N), ets:info(tab(N), size)]),
    open_data_ets(N - 1).

save_formation_role({Rid, SrvId}) ->
    case ets:lookup(tab(Rid), {Rid, SrvId}) of 
        [D] ->
            dets:insert(tab(Rid), D);
        _ -> skip 
    end;
save_formation_role(0) ->
    ok;
save_formation_role(N) ->
    L = [R || R = #formation_role{id = Id} <- ets:tab2list(tab(N)), ets:member(formation_role_update, Id)],
    dets:insert(tab(N), L),
    ?INFO("数据保存:~w === ~w", [tab(N), length(L)]),
    save_formation_role(N - 1).

to_match_data(#formation_role{id = Id, lev = Lev, power = Power, max_power = MaxPower, zone_id = ZoneId}) ->
    #formation_role_match{id = Id, lev = Lev, power = Power, max_power = MaxPower, zone_id = ZoneId}.
