%%----------------------------------------------------
%% 称号管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(honor_mgr).
-behaviour(gen_server).
-export([
        clear/1
        ,del/2
        ,replace/3
        ,add/3
        ,add/4
        ,lookup/1
        ,role_honors/1
    ]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("honor.hrl").

%% 查找指定键信息
lookup(Key) ->
    case catch ets:lookup(honor_info, Key) of
        [H = #honor_info{}] -> H;
        _ -> #honor_info{key = Key}
    end.

%% @doc 获取角色称号
-spec role_honors(role_id()) -> list().
role_honors(RoleId) ->
    L = ets:tab2list(honor_info),
    do_role_honors(L, RoleId, []).
do_role_honors([], _RoleId, L) ->
    L;
do_role_honors([#honor_info{list = List} | T], RoleId, L) ->
    case lists:keyfind(RoleId, 1, List) of 
        {RoleId, HonorId}  -> do_role_honors(T, RoleId, [HonorId | L]);
        _ -> do_role_honors(T, RoleId, L)
    end.

%% @doc 清空指定类型称号
-spec clear(Key::atom()) -> any().
clear(Key) ->
    gen_server:cast(?MODULE, {clear, Key}).

%% @doc 删除指定类型指定角色的所有称号
-spec del(Key::atom() | [atom()], role_id()) -> ok.
del([], _RoleId) -> ok;
del([Key | T], RoleId) ->
    del(Key, RoleId),
    del(T, RoleId);
del(Key, RoleId) ->
    gen_server:cast(?MODULE, {del, Key, RoleId}).

%% @doc 替换指定类型称号获得者
%% Gainers = [{Rid::role_id(), HonorId}...]
%% Time 时间：0:表示长期有效 unixtime():有期到指定时间
-spec replace(Key::atom(), Gainers::list(), Time::non_neg_integer()) -> any().
replace(Key, [], _Time) ->
    gen_server:cast(?MODULE, {clear, Key});
replace(Key, Gainers = [_ | _], Time) ->
    gen_server:cast(?MODULE, {replace, Key, Gainers, Time});
replace(_Key, _Gainers, _Time) ->
    ?ERR("非法请求：key:~w Gainers:~w Time:~w", [_Key, _Gainers, _Time]).

%% @doc 增加指定类型获得者
%% RoleInfo = {Rid::role_id(), HonorId} || [{role_id(), HonorId}...]
%% Time 时间：0:表示长期有效 unixtime():有期到指定时间
-spec add(Key::atom(), RoleInfo::tuple() | list(), Time::non_neg_integer()) -> any().
add(Key, RoleInfo, Time) ->
    gen_server:cast(?MODULE, {add, Key, RoleInfo, Time}).

%% 称号发放
add({_, SrvId}, Key, RoleInfo, Time) ->
    cross:cast(SrvId, ?MODULE, add, [Key, RoleInfo, Time]).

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
    d_ets_lib:new_d_ets(honor_info, "dets/honor_info.dets", #honor_info.key, set),
    d_ets_lib:load_dets_to_ets(honor_info, undefined),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 删除指定称号发放信息
handle_cast({clear, Key}, State) ->
    #honor_info{list = List} = lookup(Key),
    [honor:apply_del(Rid, HonorId) || {Rid, HonorId} <- List],
    d_ets_lib:clear_d_ets(honor_info, Key),
    {noreply, State};

%% @doc 删除指定角色称号
handle_cast({del, Key, RoleId}, State) ->
    HonorInfo = #honor_info{list = List} = lookup(Key),
    NewList = [{Rid, HonorId} || {Rid, HonorId} <- List, Rid =/= RoleId],
    d_ets_lib:save_d_ets(honor_info, HonorInfo#honor_info{list = NewList}),
    [honor:apply_del(Rid, HonorId) || {Rid, HonorId} <- List, Rid =:= RoleId],
    {noreply, State};

%% 替换指定称号信息
handle_cast({replace, Key, NewGainers, NewTime}, State) ->
    #honor_info{list = OldGainers, end_time = OldTime} = lookup(Key),
    d_ets_lib:save_d_ets(honor_info, #honor_info{key = Key, list = NewGainers, end_time = NewTime}),
    do_replace(OldGainers, NewGainers, OldTime, NewTime),
    {noreply, State};

%% 为指定称号信息增加获得者
handle_cast({add, Key, AddRoles = [_ | _], Time}, State) ->
    HonorInfo = #honor_info{list = List} = lookup(Key),
    d_ets_lib:save_d_ets(honor_info, HonorInfo#honor_info{list = List ++ AddRoles, end_time = Time}),
    [honor:apply_add(Rid, HonorId) || {Rid, HonorId} <- AddRoles],
    {noreply, State};
handle_cast({add, Key, RoleInfo = {Rid, HonorId}, Time}, State) ->
    HonorInfo = #honor_info{list = List} = lookup(Key),
    case lists:keyfind(Rid, 1, List) of
        false -> 
            d_ets_lib:save_d_ets(honor_info, HonorInfo#honor_info{list = [RoleInfo | List], end_time = Time});
        _ ->
            NewList = lists:keyreplace(Rid, 1, List, RoleInfo),
            d_ets_lib:save_d_ets(honor_info, HonorInfo#honor_info{list = NewList, end_time = Time})
    end,
    honor:apply_add(Rid, HonorId),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:save(honor_info),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 进行称号替换
do_replace(OldGainers, NewGainers, Time, Time) -> %% 时间一致
    AddGainers = NewGainers -- OldGainers,
    DelGainers = OldGainers -- NewGainers,
    [honor:apply_del(Rid, HonorId) || {Rid, HonorId} <- DelGainers],
    [honor:apply_add(Rid, HonorId) || {Rid, HonorId} <- AddGainers];
do_replace(OldGainers, NewGainers, _OldTime, _NewTime) -> %% 时间不一致
    [honor:apply_del(Rid, HonorId) || {Rid, HonorId} <- OldGainers],
    [honor:apply_add(Rid, HonorId) || {Rid, HonorId} <- NewGainers].
