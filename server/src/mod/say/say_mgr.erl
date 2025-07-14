%%----------------------------------------------------
%  聊天管理进程
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(say_mgr).
-behaviour(gen_server).
-export([add_cache/1, get_cache/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
    world_say_list = []
    ,cross_say_list = []
    ,province_say_list = []
    ,cache_id = 1
}).
-include("common.hrl").
-include("say.hrl").
-define(say_cache_id_max, 10000).

%% @doc 增加数据到缓存中(聊天信息中使用 如物品／伙伴／其它)
-spec add_cache(tuple()) -> pos_integer().
add_cache(Data) ->
    {ok, Id} = call(get_cache_id),
    ets:insert(say_cache, {Id, Data}),
    Id.

%% @doc 获取缓存数据
-spec get_cache(pos_integer()) -> {ok, tuple()} | false.
get_cache(Id) ->
    case ets:lookup(say_cache, Id) of
        [{_, Data}] -> {ok, Data};
        _ -> false 
    end.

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
    dets:open_file(say_private_offline_msg, [{file, "./dets/say_private_offline_msg.dets"}, {keypos, 1}]),
    ets:new(say_private_offline_msg, [set, named_table, public, {keypos, 1}]),
    ets:new(say_cache, [set, named_table, public, {keypos, 1}]),
    ets:new(say_report, [set, named_table, public, {keypos, 1}]),
    ets:new(say_mention, [set, named_table, public, {keypos, 1}]),
    ets:new(say_history, [set, named_table, public, {keypos, #say_history.id}]),
    ets:new(violators_record, [set, named_table, public, {keypos, #violators_record.id}]),
    ets:insert(say_mention, {?say_channel_world, 0}),
    ets:insert(say_mention, {?say_channel_guild, 0}),
    ets:new(role_face_report, [set, named_table, public, {keypos, 1}]),
    load(),
    util:set_timer(clear_violators_timer, {0,0,0}, clear_violators),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 获取一个缓存ID
handle_call(get_cache_id, _From, State = #state{cache_id = Id}) when Id >= ?say_cache_id_max ->
    {reply, {ok, Id}, State#state{cache_id = 1}};
handle_call(get_cache_id, _From, State = #state{cache_id = Id}) ->
    {reply, {ok, Id}, State#state{cache_id = Id + 1}};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 离线信息
handle_info({add_private_offine_msg, RoleId, SaySend = #say_send{id = FromRoleId, msg_list = MsgList1}}, State) ->
    SendL = lookup_send(RoleId),
    NewSendL = case lists:keyfind(FromRoleId, #say_send.id, SendL) of
         false -> lists:sublist([SaySend | SendL], 20);
         #say_send{msg_list = [_ | MsgList]} when length(MsgList) >= 19 ->
               NewSaySend = SaySend#say_send{msg_list = MsgList ++ MsgList1},
               lists:keyreplace(FromRoleId, #say_send.id, SendL, NewSaySend);
         #say_send{msg_list = MsgList} ->
               NewSaySend = SaySend#say_send{msg_list = MsgList ++ MsgList1},
               lists:keyreplace(FromRoleId, #say_send.id, SendL, NewSaySend)
    end,
    ets:insert(say_private_offline_msg, {RoleId, NewSendL}),
    dets:insert(say_private_offline_msg, {RoleId, NewSendL}),
    {noreply, State};

%% 删除角色离线信息
handle_info({del_private_offline_msg, RoleId, FromRoleId}, State) ->
    SendL = lookup_send(RoleId),
    NewSendL = lists:keydelete(FromRoleId, #say_send.id, SendL),
    ets:insert(say_private_offline_msg, {RoleId, NewSendL}),
    dets:insert(say_private_offline_msg, {RoleId, NewSendL}),
    {noreply, State};

%% 删除角色离线信息
handle_info({del_private_offline_msg, RoleId}, State) ->
    ets:delete(say_private_offline_msg, RoleId),
    dets:delete(say_private_offline_msg, RoleId),
    {noreply, State};

%% 删除指定角色的聊天信息
handle_info({del_say, {Rid,SrvId}}, State = #state{world_say_list = L}) ->
    NewL = [I || I = {_XTime, {[R], _XChannel, _XLen, _XMsg}} <- L, (element(1, R) =/= Rid orelse element(2,R) =/= SrvId)],
    role_group:pack_send(world, 12704, {Rid,SrvId}),
    {noreply, State#state{world_say_list = NewL}};

%% 聊天记录
handle_info({say, ?say_channel_world, SayData}, State = #state{world_say_list = L}) ->
    Now = date:unixtime(),
    L1 = L ++ [{Now, SayData}],
    NewL = case length(L1) > 30 of
        true -> %% 限制最大保存记录数
            [_ | L2] = L1,
            L2;
        _ ->
            L1 
    end,
    {noreply, State#state{world_say_list = NewL}};

handle_info({say, ?say_channel_cross, SayData}, State = #state{cross_say_list = L}) ->
    Now = date:unixtime(),
    L1 = L ++ [{Now, SayData}],
    NewL = case length(L1) > 30 of
               true -> %% 限制最大保存记录数
                   [_ | L2] = L1,
                   L2;
               _ ->
                   L1
           end,
    {noreply, State#state{cross_say_list = NewL}};

handle_info({say, ?say_channel_province, PName, SayData}, State = #state{province_say_list = List}) ->
    Now = date:unixtime(),
    NewList =
    case lists:keyfind(PName, 1, List) of
        {_, L} ->
            L1 = L ++ [{Now, SayData}],
            case length(L1) > 10 of
                true -> %% 限制最大保存记录数
                   [_ | L2] = L1,
                   lists:keystore(PName, 1, List, {PName, L2});
                _ ->
                   lists:keystore(PName, 1, List, {PName, L1})
            end;
        _ ->
            lists:keystore(PName, 1, List, {PName, [{Now, SayData}]})
    end,
    {noreply, State#state{province_say_list = NewList}};

%% 推送世界聊天信息
handle_info({world_say_push, RoleId, ConnPid, PName, Lev}, State = #state{world_say_list = WL, cross_say_list = CL, province_say_list = PL}) ->
    Now = date:unixtime(),
    L1 = [{XRoleInfo, XChannel, XLen, XMsg, XTime} || {XTime, {XRoleInfo, XChannel, XLen, XMsg, _}} <- WL, (Now - XTime) =< ?hour_s(6)
        andalso (XChannel =/= ?say_channel_cross orelse Lev >= misc_data:get_const(cross_level))],
    L2 = [{XRoleInfo, XChannel, XLen, XMsg, XTime} || {XTime, {XRoleInfo, XChannel, XLen, XMsg, _}} <- CL, (Now - XTime) =< ?hour_s(6)
        andalso Lev >= misc_data:get_const(cross_level)],
    L3 = case lists:keyfind(PName, 1, PL) of
             {_, L4} ->
                 [{XRoleInfo, XChannel, XLen, XMsg, XTime} || {XTime, {XRoleInfo, XChannel, XLen, XMsg, _}} <- L4, (Now - XTime) =< ?hour_s(6)
                     andalso Lev >= misc_data:get_const(province_level)];
             _ -> []
         end,
    case L1 ++ L2 ++ L3 of
        NewL = [_ | _] ->
            role:pack_send(ConnPid, 12766, {?say_channel_world, NewL});
        _ ->
            skip

    end,
    case lookup_send(RoleId) of
        SendL = [#say_send{id = {FromRid, FromSrvId}, name = FromName, career = FromCareer} | _] ->
            role:pack_send(ConnPid, 12722, {SendL}),
            notice_below:send_private(ConnPid, {FromRid, FromSrvId, FromName, FromCareer});
        _ -> []
    end,
    {noreply, State};

%% 聊天记录
handle_info({mention, Msg, Channel, SenderInfo}, State) ->
    say:mention(Msg, Channel, SenderInfo),
    {noreply, State};

%% 清空聊天记录
handle_info({clear}, State) ->
    {noreply, State#state{world_say_list = [], cross_say_list = [], province_say_list = []}};

%% 清空举报信息
handle_info(clear_violators, State) ->
    ets:delete_all_objects(violators_record),
    ets:delete_all_objects(role_face_report),
    Now = date:unixtime(),
    ets:select_delete(say_history, [{{'_','_','$1','_'},[{'<','$1',Now}],[true]}]),
    util:set_timer(clear_violators_timer, {0,0,0}, clear_violators),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%---------------------------------------
%% 内部方法
%%---------------------------------------

%% 版本转换
say_send_ver({say_send, Id, Name, Sex, Career, Lev, FaceId, VipLev, Capacity, HeadBid, ChatBubble, MsgList}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    say_send_ver({say_send, Id, Name, Sex, Career, Lev, FaceId, VipLev, Capacity, HeadBid, ChatBubble, MsgList, FaceUpdateTime, FaceFile});
say_send_ver(SaySend = #say_send{}) ->
    SaySend.

%% 加载数据
load() ->
    Fun = fun({RoleId, L}) ->
         L1 = [say_send_ver(Send) || Send <- L],
         NewL = [Send#say_send{msg_list = [M || M = #say_msg{} <- MsgL]} || Send = #say_send{msg_list = MsgL} <- L1],
         ets:insert(say_private_offline_msg, {RoleId, NewL}),
         continue
    end,
    dets:traverse(say_private_offline_msg, Fun).

%% 获取角色离线信息
lookup_send(RoleId) ->
    case ets:lookup(say_private_offline_msg, RoleId) of 
        [{_, L}] -> L;
        _ -> []
    end.
