%% ---------------------------------------
%% 公告管理进程
%% @author whjing2012
%% ---------------------------------------
-module(notice_mgr).
-behaviour(gen_server).
-export([start_link/0, info/1, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-include("common.hrl").
-define(interval, 5).     %% 2条公告之间间隔为1秒

-record(state, {
    notice_list = []        %% 公告列表
}).

-record(notice, {
    id = 0
    , position = 0         %% 位置:1-顶部公告;2-左下角公告
    , sort = 0
    , start_time = 0
    , end_time = 0
    , time_interval = 0
    , content = <<>>
    , extra = <<>>
    , channel = <<>>
}).

info(Msg) -> ?MODULE ! Msg.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

stop() -> ok.

init([]) ->
    ?INFO("开始启动..."),
    util:set_timer({notice_mgr, load}, 2, ?MODULE, load_notice),
    {ok, undefined}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 从数据库加载，并设置好闹钟
handle_info(load_notice, _State) ->
    ?DEBUG("测试 load_notice"),
    util:unset_all_timer(),
    State2 = load(),
    {noreply, State2};

%% 发送公告，并检测
handle_info({notice, Id}, State = #state{notice_list = NoticeList}) ->
    case lists:keyfind(Id, #notice.id, NoticeList) of
        false -> ignore;
        Notice = #notice{start_time = StartTime, end_time = EndTime, time_interval = TimeInterval} ->
            Now = date:unixtime(),
            %% 设置时间
            if
                Now > EndTime + TimeInterval ->        %% 已经过来结束时间就算了
                    ignore;
                Now < StartTime ->                      %% 还未开始
                    util:set_timer({notice_mgr, notice, Id}, StartTime, {notice, Id});
                true ->
                    do_notice(Notice),      %% 广播
                    util:set_timer({notice_mgr, notice, Id}, TimeInterval, {notice, Id})
            end
    end,
    {noreply, State};

%% 延时公告
handle_info({delay_notice, Time, Data}, State) ->
    erlang:send_after(Time, self(), {delay_notice, Data}),
    {noreply, State};
handle_info({delay_notice, Data}, State) ->
    role_group:pack_send(world, 12761, Data),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(normal, _State) ->
    util:unset_all_timer(),
    ok;
terminate(Reason, _State) ->
    util:unset_all_timer(),
    ?ERR("~w", [Reason]).

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% =================== 私有函数 ====================
load() ->
    L = load_db(),
    Now = date:unixtime(),
    check_notice(L, 0, Now),
    #state{notice_list = L}.

%% 从数据库中加载
load_db() ->
    Sql = "SELECT `id`,`position`,`sort`,`st`,`et`,`time_interval`,`content`,`extra`,`channel` FROM `mod_notice` WHERE (`is_play`=1) AND (`et` > ?)",
    Now = date:unixtime(),
    L = case db:get_all(Sql, [Now]) of
        {ok, Data} -> Data;
        _ -> []
    end,
    %% 这里控制间隔事件，最小20秒，怕填错
    NoticeList = [#notice{id = Id, position = Position, sort = Sort, start_time = St, end_time = Et,
                          time_interval = max(20, TimeInterval), content = Content, extra = Extra, channel = parse_channel(Channel)} || [Id, Position, Sort, St, Et, TimeInterval, Content, Extra, Channel] <- L],
    case NoticeList =:= [] of
        true -> [];
        false -> list_util:keysort(#notice.sort, NoticeList)
    end.

%% @doc 渠道解析
parse_channel(S) -> 
    case catch util:string_to_term(S) of 
        {ok, L = [I | _]} when is_binary(I) -> L;
        _ -> all 
    end.

%% 检测
check_notice([], _I, _Now) -> ok;
check_notice([#notice{id = Id, start_time = StartTime, end_time = EndTime} | L], I, Now) ->
    if
        Now > EndTime + I * ?interval ->        %% 已经过来结束时间就算了
            check_notice(L, I, Now);
        Now < StartTime ->                      %% 还未开始
            util:set_timer({notice_mgr, notice, Id}, StartTime - Now + I * ?interval, {notice, Id}),
            check_notice(L, I + 1, Now);
        true ->
            util:set_timer({notice_mgr, notice, Id}, I * ?interval, {notice, Id}),
            check_notice(L, I + 1, Now)
    end.

%% 广播
do_notice(#notice{position = Position, content = Content, channel = Channel}) ->
    case Position of
        1 -> %% 顶部公告
            do_broadcast(Channel, null, sys_top, Content);
        2 ->
            do_broadcast(Channel, null, sys, Content);
        _ -> ignore
    end.
do_broadcast(Channels, RangeArg, BroadcastType, Msg) when is_list(Channels) ->
    notice:broadcast({channel, Channels}, RangeArg, BroadcastType, Msg);
do_broadcast(_, RangeArg, BroadcastType, Msg) ->
    notice:broadcast(world, RangeArg, BroadcastType, Msg).
