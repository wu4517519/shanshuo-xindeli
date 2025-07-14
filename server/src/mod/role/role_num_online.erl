%%%-------------------------------------------------------------------
%%% 统计最大在线人数
%% @author whjing2011@gmail.com
%%%-------------------------------------------------------------------
-module(role_num_online).

-behaviour(gen_server).
-export([
      start_link/0
    , inc_channel_online/1
    , dec_channel_online/1
    , switch_channel_online/2
    , del_channel/1
]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).

-define(save_time, 300).      %%保存时间间隔
-include("common.hrl").

-record(state, {
    platform = <<>>
    ,zone_id 
    ,channel_online=[]        %%平台在线人数
}
).


start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 增加平台在线人数
inc_channel_online(Channel) ->
    ?MODULE ! {inc_channel_online, Channel}.

%% 减少平台在线人数
dec_channel_online(Channel) ->
    ?MODULE ! {dec_channel_online, Channel}.

%% @doc 切换渠道
switch_channel_online(Channel, Channel) -> ok;
switch_channel_online(Channel1, Channel2) ->
    dec_channel_online(Channel1),
    inc_channel_online(Channel2).

del_channel(Channel) ->
    ?MODULE ! {del_channel, Channel}.

%%-----------------private--------------------------------------------------
init([]) ->
    ?INFO("开始启动..."),
    {_Date, {_, Min, S}} = erlang:localtime(),
    process_flag(trap_exit, true),
    Sec = util:uint(?save_time - (Min*60+S) rem ?save_time),
    util:set_timer(clock_save, Sec, save),
    {ok, #state{platform = list_to_binary(sys_env:get(platform)), zone_id = sys_env:get(zone_id)}}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(save, State) ->
    util:set_timer(clock_save, ?save_time, save),
    save(State),
    {noreply, State};

handle_info({inc_channel_online, Channel}, State=#state{channel_online = ChannelOnline}) ->
    Num = list_util:keyfind(Channel, ChannelOnline, 0),
    NewChannelOnline = lists:keystore(Channel, 1, ChannelOnline, {Channel, Num+1}),
    {noreply, State#state{channel_online = NewChannelOnline}};

handle_info({dec_channel_online, Channel}, State=#state{channel_online = ChannelOnline}) ->
    Num = list_util:keyfind(Channel, ChannelOnline, 0),
    NewChannelOnline = lists:keystore(Channel, 1, ChannelOnline, {Channel, max(0, Num-1)}),
    {noreply, State#state{channel_online = NewChannelOnline}};

handle_info({del_channel, Channel}, State=#state{channel_online = ChannelOnline}) ->
    NewChannelOnline = lists:keydelete(Channel, 1, ChannelOnline),
    {noreply, State#state{channel_online = NewChannelOnline}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%-----------------私有函数---------------------
save(State = #state{platform = Platform, zone_id = ZoneId, channel_online = ChannelOnline}) ->
    Log = #{"product_name" => ?GAME_NAME, "platform_name" => Platform, "gameserver_no" => ZoneId, "date_time" => log_util:date_time(), "header_type"=><<"online">>},
    [log_mgr:write(Log#{"channel_name" => Channel, "num" => Num})||{Channel, Num}<-ChannelOnline, Num > 0],
    State.

