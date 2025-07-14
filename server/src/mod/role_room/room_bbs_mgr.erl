%%----------------------------------------------------
%% 留言板管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_bbs_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_id = 1}).
-include("common.hrl").
-include("role_room.hrl").
-export([
    get_tar_bbs_num/1
    ,get_bbs_num/1
    ,get_message/3
    ,get_message_info/3
    ,role_login/2
    ,get_bbs_info/2
    ,get_bbs_info2/2
    ,get_bbs_by_id/1
]).

%% @doc 角色登录时推送留言板灯泡
role_login(Id, Num) ->
    case ets:lookup(room_bbs_message_below, Id) of
        L = [_|_] ->
            Fun = fun(#room_bbs_message_below{role_id = {Rid, Sid}, name = Name, bbs_id = BbsId}, Acc) ->
                case Id == {Rid, Sid} of
                    true ->
                        notice_below:send(bbs_message_reply_self),
                        [true];
                    _ ->
                        notice_below:send(Id, bbs_message_reply, [{1, Rid}, {2, BbsId}], [{1,Sid}, {2, Name}]),
                        Acc
                end
            end,
            IsSend = lists:foldl(Fun, [], L),
            case IsSend of
                [true|_] -> skip;
                _ ->
                    MaxNum = room_bbs_mgr:get_bbs_num(Id),
                    case Num < MaxNum of
                        true -> notice_below:send(bbs_message);
                        _ -> skip
                    end
            end;
        _ ->
            MaxNum = room_bbs_mgr:get_bbs_num(Id),
            case Num < MaxNum of
                true -> notice_below:send(bbs_message);
                _ -> skip
            end
    end.

%% @doc 获取玩家指定留言信息
get_bbs_info(RoleId, BbsId) ->
    catch cluster_lib:call(element(2, RoleId), ?MODULE, get_bbs_info2, [RoleId, BbsId]).
get_bbs_info2(RoleId, BbsId) ->
    L = get_bbs_by_id(RoleId),
    lists:keyfind(BbsId, #room_bbs_message.bbs_id, L).

%% @doc 获取玩家留言板数据
get_message(RoleId, Start, Num) ->
    case catch cluster_lib:call(element(2, RoleId), ?MODULE, get_message_info, [RoleId, Start, Num]) of
        {ok, MaxNum, List} -> {MaxNum, List};
        _ -> {0, []}
    end.
get_message_info(RoleId, Start, Num) ->
    L = get_bbs_by_id(RoleId),
    NewL = to_push_list(lists:reverse(lists:keysort(#room_bbs_message.bbs_id, L)), Start, Num),
    {ok, length(NewL), NewL}.
to_push_list(L, 0, Num) ->
    {L2, _} = list_util:split(Num,  L),
    L2;
to_push_list(L, Start, Num) ->
    lists:sublist(lists:reverse(L), Start, Num).


%% @doc 获取留言板设置信息
get_tar_bbs_num(RoleId) ->
    cluster_lib:call(element(2, RoleId), ?MODULE, get_bbs_num, [RoleId]).
get_bbs_num(RoleId) ->
    L = get_bbs_by_id(RoleId),
    length(L).

get_bbs_by_id(RoleId) ->
    case ets:lookup(room_bbs_message_load, RoleId) of
        [{RoleId, true}|_] ->
            case ets:lookup(room_bbs_message, RoleId) of
                L = [_|_] ->
                    [do_bbs_msg_ver(Date) || Date <- L];
                _ -> []
            end;
        _ ->
            ets:insert(room_bbs_message_load, {RoleId, true}),
            case dets:lookup(room_bbs_message, RoleId) of
                L = [_|_] ->
                    NewL = [do_bbs_msg_ver(Date) || Date <- L],
                    ets:insert(room_bbs_message, NewL),
                    dets:delete(room_bbs_message, RoleId),
                    dets:insert(room_bbs_message, NewL),
                    NewL;
                _ -> []
            end
    end.
do_bbs_msg_ver({room_bbs_message, Id, BbsId, BbsType, ReplyName, ReplyBbsId, ReplyId, Msg, Time, TarId, FaceId, AvatarId, Lev, Sex, Name}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_bbs_msg_ver({room_bbs_message, Id, BbsId, BbsType, ReplyName, ReplyBbsId, ReplyId, Msg, Time, TarId, FaceId, AvatarId, Lev, Sex, Name, FaceUpdateTime, FaceFile});
do_bbs_msg_ver(Data = #room_bbs_message{}) ->
    Data;
do_bbs_msg_ver(Data) ->
    ?ERR("留言板数据版本转换失败:~w", [Data]),
    Data.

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
    %% 留言板灯泡信息(产生灯泡信息时存，在玩家点击灯泡后删除)
    dets:open_file(room_bbs_message_below, [{file, "./dets/room_bbs_message_below.dets"}, {keypos, #room_bbs_message_below.id}, {type, duplicate_bag}]),
    ets:new(room_bbs_message_below, [duplicate_bag,named_table, public, {keypos, #room_bbs_message_below.id}]),
    ets:from_dets(room_bbs_message_below, room_bbs_message_below),
    %% 留言板信息
    dets:open_file(room_bbs_message, [{file, "./dets/room_bbs_message.dets"}, {keypos, #room_bbs_message.id}, {type, duplicate_bag}]),
    ets:new(room_bbs_message, [duplicate_bag,named_table, public, {keypos, #room_bbs_message.id}]),
    ets:new(room_bbs_message_load, [set,named_table, public, {keypos,1}]),
%%    ets:from_dets(room_bbs_message, room_bbs_message),
    NextId = sys_env:get(room_bbs_mgr_next_id, 1),
    State = #state{next_id = NextId},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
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
            {noreply, State}
    end.

terminate(_Reason, _State = #state{next_id = NextId}) ->
    sys_env:save(room_bbs_mgr_next_id, NextId),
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
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 增加留言板信息
do_handle_info({add, BbsMsgT}, State = #state{next_id = BbsId}) ->
    BbsMsg = #room_bbs_message{id = RoleId, tar_id = Id} = BbsMsgT#room_bbs_message{bbs_id = BbsId},
    ets:insert(room_bbs_message, BbsMsg),
    dets:insert(room_bbs_message, BbsMsg),
    case role_query:local_pid(by_id, RoleId) of
        {ok, Pid} ->
            role:apply(async, Pid,{fun(R) ->
                case Id == RoleId of
                    true ->
                        room_bbs:push_new_msg(R, BbsMsg),
                        NewR = room_bbs:calc_bbs_info(R),
                        {ok, NewR};
                    _ ->
                        notice_below:send(bbs_message),
                        room_bbs:push_new_msg(R, BbsMsg),
                        role_lib:cast(by_id, Id, {room_bbs, push_new_msg, [BbsMsg]}),
                        {ok, R}
                end
            end});
        _ ->
            role_lib:cast(by_id, Id, {room_bbs, push_new_msg, [BbsMsg]}),
            skip
    end,
    NNextId = BbsId + 1,
    sys_env:save(room_bbs_mgr_next_id, NNextId),
    {noreply, State#state{next_id = NNextId}};

%% 增加留言板回复信息 留言板主人处理
do_handle_info({add_back, BbsMsgT}, State = #state{next_id = BbsId}) ->
    BbsMsg = #room_bbs_message{id = RoleId, reply_id = ReplyId, tar_id = Id, name = Name} = BbsMsgT#room_bbs_message{bbs_id = BbsId},
    ets:insert(room_bbs_message, BbsMsg),
    dets:insert(room_bbs_message, BbsMsg),
    %% 1、对留言板主人发送灯泡
    case role_query:local_pid(by_id, RoleId) of
        {ok, Pid} ->
            role:apply(async, Pid,{fun(R) ->
                room_bbs:push_new_msg(R, BbsMsg),
                case Id == RoleId of
                    true ->
                        NewR = room_bbs:calc_bbs_info(R),
                        {ok, NewR};
                    _ ->
                        role_lib:cast(by_id, Id, {room_bbs, push_new_msg, [BbsMsg]}),
                        notice_below:send(bbs_message_reply_self),
                        Below = #room_bbs_message_below{id = RoleId, role_id = RoleId, name = Name, bbs_id = BbsId},
                        ets:insert(room_bbs_message_below, Below),
                        dets:insert(room_bbs_message_below, Below),
                        {ok, R}
                end
            end});
        _ ->
            role_lib:cast(by_id, Id, {room_bbs, push_new_msg, [BbsMsg]}),
            Below = #room_bbs_message_below{id = RoleId, role_id = RoleId, name = Name, bbs_id = BbsId},
            ets:insert(room_bbs_message_below, Below),
            dets:insert(room_bbs_message_below, Below)
    end,
    if
        ReplyId == RoleId -> skip;
        ReplyId == Id -> skip;
        true -> cluster_lib:cast(element(2, ReplyId), room_bbs_mgr, info, [{add_back2, BbsMsg}])
    end,
    NNextId = BbsId + 1,
    sys_env:save(room_bbs_mgr_next_id, NNextId),
    {noreply, State#state{next_id = NNextId}};

%% 增加留言板回复信息 留言板评论主人处理
do_handle_info({add_back2, #room_bbs_message{id = RoleId = {Rid, Sid}, bbs_id = BbsId, name = Name, reply_id = ReplyId}}, State) ->
    case role_query:local_pid(by_id, ReplyId) of
        {ok, Pid} ->
            role:apply(async, Pid,{fun(R) ->
                notice_below:send(ReplyId, bbs_message_reply, [{1, Rid}, {2, BbsId}], [{1,Sid}, {2, Name}]),
                {ok, R}
            end});
        _ -> ok
    end,
    Below = #room_bbs_message_below{id = ReplyId, role_id = RoleId, name = Name, bbs_id = BbsId},
    ets:insert(room_bbs_message_below, Below),
    dets:insert(room_bbs_message_below, Below),
    {noreply, State};

%% 删除留言板信息(封号删除调用)
do_handle_info({del_msg, RoleId}, State) ->
    ets:delete(room_bbs_message, RoleId),
    dets:delete(room_bbs_message, RoleId),
    ets:delete(room_bbs_message_below, RoleId),
    dets:delete(room_bbs_message_below, RoleId),
    ets:match_delete(room_bbs_message, #room_bbs_message{tar_id = RoleId, _ = '_'}),
    dets:match_delete(room_bbs_message, #room_bbs_message{tar_id = RoleId, _ = '_'}),
    {noreply, State};


%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.