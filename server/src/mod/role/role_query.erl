%%----------------------------------------------------
%% 角色查询接口
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_query).
-behaviour(gen_server).
-export([
        pid/2
        ,pid/3
        ,conn_pid/2
        ,conn_pid/3
        ,index/2
        ,index/3
        ,cache/2
        ,cache/3
        ,rec/3
        ,rec/4
        ,attr/3
        ,attr/4

        ,local_pid/2
        ,local_pid/3
        ,local_conn_pid/2
        ,local_conn_pid/3
        ,local_index/2
        ,local_index/3
        ,local_cache/2
        ,local_cache/3
        ,local_rec/3
        ,local_rec/4
        ,local_attr/2
        ,local_attr/3
        ,local_attr/4

        ,clean/1
        ,sync_cache/1
        ,sync_index/1
        ,kick_all_offline/0
        ,check_online/1
        ,search_name/4
    ]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("role_online.hrl").
-include("role_query.hrl").
-include("link.hrl").
-include("dungeon.hrl").
-include("face.hrl").

%% @doc 跨服查询角色进程ID
-spec pid(Type, Id, SrvId) -> {ok, pid()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
pid(by_id, {Id, SrvId}) -> pid(by_id, Id, SrvId).
pid(by_id, Id, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_pid, [by_id, Id, SrvId]);
pid(by_name, Name, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_pid, [by_name, Name, SrvId]).

%% @doc 跨服查询角色连接进程ID
-spec conn_pid(Type, Id, SrvId) -> {ok, pid()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
conn_pid(by_id, {Id, SrvId}) -> conn_pid(by_id, Id, SrvId).
conn_pid(by_id, Id, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_conn_pid, [by_id, Id, SrvId]);
conn_pid(by_name, Name, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_conn_pid, [by_name, Name, SrvId]).

%% @doc 跨节点查询角色索引信息
-spec index(Type, Id, SrvId) -> {ok, Rtn} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring(),
    Rtn :: #id_index{} | #name_index{}.
index(by_id, {Id, SrvId}) -> index(by_id, Id, SrvId).
index(by_id, Id, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_index, [by_id, Id, SrvId]);
index(by_name, Name, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_index, [by_name, Name, SrvId]).

%% @doc 跨节点查询角色缓存信息
-spec cache(Type, Id, SrvId) -> {ok, #role_online{}} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
cache(by_id, {Id, SrvId}) -> cache(by_id, Id, SrvId).
cache(by_id, Id, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_cache, [by_id, Id, SrvId]);
cache(by_name, Name, SrvId) ->
    cluster_lib:call(SrvId, role_query, local_cache, [by_name, Name, SrvId]).

%% @doc 跨节点查询角色的某种record数据
%% <div>注意:此函数有一定的风险，如果被查询的角色进程繁忙的话，可能会调用超时</div>
-spec rec(Type, Id, SrvId, RecName) -> {ok, tuple()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: p(),
    RecName :: atom().
rec(by_id, {Id, SrvId}, RecName) -> rec(by_id, Id, SrvId, RecName).
rec(by_id, Id, SrvId, RecName) ->
    cluster_lib:call(SrvId, role_query, local_rec, [by_id, Id, SrvId, RecName]);
rec(by_name, Name, SrvId, RecName) ->
    cluster_lib:call(SrvId, role_query, local_rec, [by_name, Name, SrvId, RecName]).

%% @doc 跨节点查询角色的某些属性
%% <div>注意:此函数有一定的风险，如果被查询的角色进程繁忙的话，可能会调用超时</div>
-spec attr(Type, Id, SrvId, Pos) -> {ok, [term()]} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring(),
    Pos :: [pos_integer()].
attr(by_id, {Id, SrvId}, Pos) -> attr(by_id, Id, SrvId, Pos).
attr(by_id, Id, SrvId, Pos) ->
    cluster_lib:call(SrvId, role_query, local_attr, [by_id, Id, SrvId, Pos]);
attr(by_name, Name, SrvId, Pos) ->
    cluster_lib:call(SrvId, role_query, local_attr, [by_name, Name, SrvId, Pos]).

%% @doc 从本节点查询角色进程ID
-spec local_pid(Type, Id, SrvId) -> {ok, pid()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
local_pid(by_id, {Id, SrvId}) -> local_pid(by_id, Id, SrvId);
local_pid(by_id, Unknow) ->
    ?ERR("从本节点查询角色进程ID[未知的参数:~w]", [Unknow]),
    {error, not_found}.
local_pid(Type, Id, SrvId) ->
    case local_index(Type, Id, SrvId) of
        {ok, #id_index{pid = Pid}} -> {ok, Pid};
        {ok, #name_index{pid = Pid}} -> {ok, Pid};
        {error, Reason} -> {error, Reason}
    end.

%% @doc 从本节点查询角色连接进程ID
-spec local_conn_pid(Type, Id, SrvId) -> {ok, pid()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
local_conn_pid(by_id, {Id, SrvId}) -> local_conn_pid(by_id, Id, SrvId).
local_conn_pid(Type, Id, SrvId) ->
    case local_index(Type, Id, SrvId) of
        {ok, #id_index{conn_pid = Pid}} -> {ok, Pid};
        {ok, #name_index{conn_pid = Pid}} -> {ok, Pid};
        {error, Reason} -> {error, Reason}
    end.


%% @doc 从本地点查询角色索引信息
%% <div>注意: 返回{error, not_found}才能确定角色不在线，其它的返回值不一定是角色不在线，可能是其它情况的错误</div>
-spec local_index(Type, Id, SrvId) -> {ok, Rtn} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring(),
    Rtn :: #id_index{} | #name_index{}.
local_index(by_id, {Id, SrvId}) -> local_index(by_id, Id, SrvId).
local_index(by_id, Id, SrvId) ->
    case catch ets:lookup(role_id_index, {Id, SrvId}) of
        [Idx] -> {ok, Idx};
        [] -> {error, not_found};
        Err -> {error, Err}
    end;
local_index(by_name, Name, _SrvId) ->
    case catch ets:lookup(role_name_index, Name) of
        [Idx] -> {ok, Idx};
        [] -> {error, not_found};
        Err -> {error, Err}
    end.

%% @doc 从本地节点查询角色缓存信息
%% <div>注意: 返回{error, not_found}才能确定角色不在线，其它的返回值代表角色不在线，可能是其它情况的错误</div>
-spec local_cache(Type, Id, SrvId) -> {ok, #role_online{}} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring().
local_cache(by_id, {Id, SrvId}) -> local_cache(by_id, Id, SrvId).
local_cache(by_id, Id, SrvId) ->
    case catch ets:lookup(role_online, {Id, SrvId}) of
        [R] -> {ok, R};
        [] -> {error, not_found};
        Err -> {error, Err}
    end;
local_cache(by_name, Name, SrvId) ->
    case local_index(by_name, Name, SrvId) of
        {error, Reason} -> {error, Reason};
        {ok, #name_index{id = {Id, _}}} -> local_cache(by_id, Id, SrvId)
    end.

%% @doc 在本节点查询角色的某种record数据
%% <div>注意:此函数有一定的风险，如果被查询的角色进程繁忙的话，可能会调用超时</div>
-spec local_rec(Type, Id, SrvId, RecName) -> {ok, tuple()} | {error, not_found} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring(),
    RecName :: atom().
local_rec(by_id, {Id, SrvId}, RecName) -> local_rec(by_id, Id, SrvId, RecName).
local_rec(by_id, Id, SrvId, RecName) ->
    case local_pid(by_id, Id, SrvId) of
        {error, Reason} -> {error, Reason};
        {ok, Pid} -> role:convert(Pid, RecName)
    end;
local_rec(by_name, Name, SrvId, RecName) ->
    case local_pid(by_name, Name, SrvId) of
        {error, Reason} -> {error, Reason};
        {ok, Pid} -> role:convert(Pid, RecName)
    end.

local_attr(Id, Pos) when is_integer(Id) ->
    local_attr(by_id, Id, game_lib:get_server_id(), Pos).


%% @doc 在本节点查询角色的某些属性
%% <div>注意:此函数有一定的风险，如果被查询的角色进程繁忙的话，可能会调用超时</div>
-spec local_attr(Type, Id, SrvId, Pos) -> {ok, [term()]} | {error, term()} when
    Type :: by_id | by_acc | by_name,
    Id :: non_neg_integer() | bitstring(),
    SrvId :: bitstring(),
    Pos :: [pos_integer()].
local_attr(by_id, {Id, SrvId}, Pos) -> local_attr(by_id, Id, SrvId, Pos).
local_attr(by_id, Id, SrvId, Pos) ->
    case local_pid(by_id, Id, SrvId) of
        {error, Reason} -> {error, Reason};
        {ok, Pid} -> role:element(Pid, Pos)
    end;
local_attr(by_name, Name, SrvId, Pos) ->
    case local_pid(by_name, Name, SrvId) of
        {error, Reason} -> {error, Reason};
        {ok, Pid} -> role:element(Pid, Pos)
    end.

%% 同步角色缓存信息
-spec sync_cache(#role{}) -> ok.
sync_cache(Role = #role{pid = RolePid, id = Id, account = Account, name = RoleName
        ,lev = Lev, sex = Sex, link = #link{conn_pid = ConnPid, socket = Socket}
        ,platform = Platform, channel = Channel, career = Career, face_id = FaceId, power = Power
        ,m_dungeon = #m_dungeon{max_dun_id = MaxDunId}
}) ->
    {ProvinceName, CityName} = role_misc:get_city_name(Role),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    ets:insert(role_online, #role_online{
          id = Id
        , pid = RolePid
        , conn_pid = ConnPid
        , name = RoleName
        , account = Account
        , lev = Lev
        , sex = Sex
        , platform = Platform
        , channel = Channel
        , career = Career
        , socket = Socket
        , face_id = FaceId 
        , face_file = FaceFile
        , face_update_time = FaceUpdateTime
        , power = Power
        , max_dun_id = MaxDunId
        , province_name = ProvinceName
        , city_name = CityName
    });
sync_cache(_Role) ->
    ok.

%% @doc 更新索引信息
-spec sync_index(#role{}) -> ok.
sync_index(#role{id = {Rid, SrvId}, pid = Pid, name = Name, account = Acc, link = #link{conn_pid = ConnPid}}) ->
    ets:insert(role_id_index, #id_index{id = {Rid, SrvId}, acc = Acc, name = Name, pid = Pid, conn_pid = ConnPid}),
    ets:insert(role_name_index, #name_index{name = Name, id = {Rid, SrvId}, pid = Pid, conn_pid = ConnPid}),
    ok.

%% @doc 清除某个角色相关的所有缓存信息
-spec clean(#role{}) -> ok.
clean(#role{id = Id, name = Name}) ->
    ets:delete(role_online, Id),
    ets:delete(role_id_index, Id),
    ets:delete(role_name_index, Name),
    ok.

%% @doc 把所有在线玩家踢下线
-spec kick_all_offline() -> ok.
kick_all_offline() ->
    Fun = fun(#id_index{pid = Pid}, _) ->
            case is_pid(Pid) of
                true -> catch role:stop(sync, Pid, <<>>);
                false -> ignore
            end
    end,
    ets:foldl(Fun, 0, role_id_index).

%% @doc 检查角色是否在线在线
-spec check_online(Ids :: [{integer(), binary()}]) -> {ok, [#role_online{}]}.
check_online([]) -> {ok, []};
check_online(Ids) when is_list(Ids) ->
    Limit = 8,
    case length(Ids) =< Limit of
        true ->
            check_online(Ids, []);
        _ ->
            {NewIds, _RestIds} = lists:split(Limit, Ids),
            check_online(NewIds, [])
    end;
check_online(_Ids) ->
    ?DEBUG("非法参数:~w", [_Ids]),
    {ok, []}.

check_online([], Rtn) -> {ok, Rtn};
check_online([{Id, SrvId} | Rest], Rtn) ->
    NewRtn =
        case cache(by_id, Id, SrvId) of
            {ok, Online = #role_online{}} ->
                [Online | Rtn];
            {error, not_found} ->
                Rtn;
            Err ->
                ?ERR("查询角色[Rid:~w]在线数据错误:~w", [{Id, SrvId}, Err]),
                Rtn
        end,
    check_online(Rest, NewRtn);
check_online([_Unknow | Rest], Rtn) ->
    check_online(Rest, Rtn).

%% @doc 根据名字查找出ID
-spec search_name(string(), pos_integer(), non_neg_integer(), non_neg_integer()) -> [#role_online{}].
search_name(Str, Num, MinLev, MaxLev) -> 
    do_search_name(ets:tab2list(role_online), util:to_list(Str), Num, MinLev, MaxLev, []).
do_search_name([], _Str, _Num, _MinLev, _MaxLev, L) -> 
    L;
do_search_name(_, _Str, 0, _MinLev, _MaxLev, L) -> 
    L;
do_search_name([R = #role_online{name = Name, lev = Lev} | T], Str, Num, MinLev, MaxLev, L) when Lev >= MinLev andalso Lev =< MaxLev ->
    case string:str(?b2l(Name), Str) of 
        0 -> do_search_name(T, Str, Num, MinLev, MaxLev, L);
        _ -> do_search_name(T, Str, Num - 1, MinLev, MaxLev, [R | L]) 
    end;
do_search_name([_ | T], Str, Num, MinLev, MaxLev, L) ->
    do_search_name(T, Str, Num, MinLev, MaxLev, L).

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
    %% 共享的角色在线信息
    ets:new(role_online, [set, named_table, public, {keypos, #role_online.id}]),
    %% 名称索引
    ets:new(role_id_index, [set, public, named_table, {keypos, #id_index.id}]),
    ets:new(role_name_index, [set, public, named_table, {keypos, #name_index.name}]),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("开始关闭", []),
    ?INFO("关闭完成", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
