%%----------------------------------------------------
%% @doc 日志flume客户端
%% 
%% @author Jangee@qq.com
%% @end
%%----------------------------------------------------
-module(log_flume).
-export([
        cfg/0
        ,init/0
        ,submit/2
        ,submit/1
        ,close/1
    ]).

-include("thrift_constants.hrl").
-include("flume_types.hrl").

%% 测试服
-define(log_flume_debug_host, "flume.game.shiyuegame.com").
-define(log_flume_debug_port, 60000).
-define(log_flume_debug_host2, "192.168.1.110").
-define(log_flume_debug_port2, 60000).
%% 正式服
-define(log_flume_host, "flume.cloudera.shiyuegame.com").
-define(log_flume_port, 60000).
-define(log_flume_host2, "flume.cloudera.shiyuegame.com").
-define(log_flume_port2, 60000).
%% 海外正式服(暂时与国内正式服一样)
-define(log_flume_overseas_host, "flume.cloudera.shiyuegame.com").
-define(log_flume_overseas_port, 60000).
-define(log_flume_overseas_host2, "flume.cloudera.shiyuegame.com").
-define(log_flume_overseas_port2, 60000).

cfg() ->
    case sys_env:get(flume_host_group) of 
        1 -> {?log_flume_host, ?log_flume_port, ?log_flume_host2, ?log_flume_port2};
        2 -> {?log_flume_overseas_host, ?log_flume_overseas_port, ?log_flume_overseas_host2, ?log_flume_overseas_port2};
        _ -> {?log_flume_debug_host, ?log_flume_debug_port, ?log_flume_debug_host2, ?log_flume_debug_port2}
    end.

init() ->
    {FlumeHost, FlumePort, FlumeHost2, FlumePort2} = cfg(),
    case thrift_client_util:new(FlumeHost, FlumePort, thrift_source_protocol_thrift, [{protocol, compact}, {framed, true}, {connect_timeout, 10000}]) of
        {ok, C1} -> {ok, C1};
        _ ->
            thrift_client_util:new(FlumeHost2, FlumePort2, thrift_source_protocol_thrift, [{protocol, compact}, {framed, true}, {connect_timeout, 10000}]) 
    end.

%% 提交已收集部分
submit(Client, Logs) ->
    %% [io:format("log====:~s==>~w~n", [Type, unicode:characters_to_binary(json:encode({struct, maps:to_list(Log)}))]) || Log = #{"header_type" := Type} <- Logs],
    Events = [#'ThriftFlumeEvent'{headers = #{"type" => Type}, body = unicode:characters_to_binary(json:encode({struct, maps:to_list(Log)}))} || Log = #{"header_type" := Type} <- Logs],
    catch thrift_client:call(Client, appendBatch, [Events]).

%% 重复提交尝试
submit(Logs) ->
    case init() of
        {ok, C0} ->
            submit(C0, Logs);
        Else -> Else
    end.

%% 关闭连接
close(undefined) ->
    ok;
close(C0) ->
    thrift_client:close(C0).

-include_lib("eunit/include/eunit.hrl").
-ifdef(TEST).
submit_test() ->
    {ok, Client} = init(),
    A = #{
        "account_id" => <<"22">>,
        "career" => <<230,136,152,229,188,147>>,
        "channel_name" => 0,
        "chr_id" => 1,
        "chr_level" => 1,
        "chr_name" => <<"中文"/utf8>>,
        "date_time" => <<"2017-5-24 2017:5:24">>,
        "device_id" => <<"virtual_1486264380_3058"/utf8>>,
        "device_type" => 0,
        "gameserver_no" => 1,
        "gender" => <<231,148,183>>,
        "ip" => <<"127.0.0.1">>,
        "log_id" => 13,
        "platform_name" => <<"local">>,
        "product_name" => <<"xiuxian">>,
        "session_id" => <<"1local1_1495596366"/utf8>>,
        "type" => <<"logout">>
    },
    #{"type" := Type} = A,
    Event = #'ThriftFlumeEvent'{headers = #{"type" => Type}, body = unicode:characters_to_binary(json:encode({struct, maps:to_list(A)}))},
    catch thrift_client:call(Client, append, [Event]).
-endif.
