%% ---------------------------------------
%% 提示模块
%% @author
%% @end
%% ---------------------------------------
-module(notice).
-export([
         alert/1
         , alert/2
         , alert/3
         , alert_frame/2
         , alert_frame/3
         , alert_ex/1
         , alert_self/1
         , open_bag_full/1
         , assets/1
         , event/1
         , event/2
         , broadcast/2
         , broadcast/4
         , broadcast_code/1
         , broadcast_interval/3
        ]).

-include("common.hrl").
-include("say.hrl").
-include("gain.hrl").
-include("role.hrl").

%% @doc 文字提示；必须在角色进程内用
%% notice:alert(?T("必须在角色进程内用；仅仅在屏幕中间提示，不用在聊天的综合显示")).
alert(<<>>) -> ok;
alert(Msg) when is_list(Msg) ->
    alert(list_to_binary(Msg));
alert(Msg) ->
    role:pack_send(12741, {Msg}).

%% @doc 文字提示；必须在角色进程内用
%% 不仅仅会在屏幕中间显示，而且会在聊天的综合频道显示
%% notice:alert_ex(?T("必须在角色进程内用，屏幕中间提示，也会在聊天的综合频道显示")).
alert_ex(<<>>) -> ok;
alert_ex(Msg) when is_list(Msg) ->
    alert_ex(list_to_binary(Msg));
alert_ex(Msg) ->
    role:pack_send(12743, {Msg}).

%% 弹框提示
%% Type 跟客户端协商
%% 0:不操作
alert_frame(Type, Msg) when is_list(Msg) ->
    alert_frame(Type, list_to_binary(Msg));
alert_frame(Type, Msg) ->
    role:pack_send(12744, {Type, Msg}).

alert_frame(RoleId, Type, Msg) when is_list(Msg) ->
    alert_frame(RoleId, Type, list_to_binary(Msg));
alert_frame(RoleId, Type, Msg) ->
    role:pack_send(RoleId, 12744, {Type, Msg}).

%% 通知消息，私聊框
alert_self(Msg) when is_list(Msg) ->
    alert(list_to_binary(Msg));
alert_self(Msg) ->
    role:pack_send(12724, {Msg}).

%%--------------------------------------------------------------------
%% @doc
%% 向客户端推送获得资产/物品展示
%% Opt: 0为失去；1为获得；
%% @end
%%--------------------------------------------------------------------
-spec assets(AssetsList :: [#gain{} | #loss{}]) -> ok.
assets([]) -> ok;
assets(Gains) ->
    Source = util:get(assets_source_titan_dragon, 0),
    erase(assets_source_titan_dragon),
    case format:gain_to_cli_drop(Gains) of
        List when is_list(List) ->
            role:pack_send(12742, {List, Source});
        _ -> ok
    end.

event(Msg) when is_list(Msg) ->
    event(list_to_binary(Msg));
event(Msg) ->
    role:pack_send(12799, {Msg}).

event(Id, Msg) when is_list(Msg) ->
    event(Id, list_to_binary(Msg));
event(Id, Msg) ->
    role:pack_send(Id, 12799, {Msg}).

%% Range = {ConnPid, RolePid} | {Rid, _SrvId} | ConnPid | #link{}
%% @doc 文字提示
%% notice:alert({Rid, _SrvId}, ?T("不能再角色进程内调用")).
%% notice:alert(ConnPid, ?T("消息")).
alert(Range, Msg) ->
    alert(Range, undefined, Msg).

%%            地图对应参数         世界，不用参数   个人，不用参数
%% Range =    [map            ]  [world]       [{ConnPid, RolePid} | {Rid, _SrvId} | ConnPid | #link{}]
%% RangeArg = [MapId | MapPid ]  [undefined]   [undefined]
%% @doc 文字提示
%% notice:alert(world, undefined,  ?T("消息")).
%% notice:alert(map, MapPid,  ?T("消息")).
%% notice:alert({Rid, _SrvId}, undefined,  ?T("不能再角色进程内调用")).
%% notice:alert(ConnPid, undefined, ?T("消息")).
alert(_Range, _RangeArg, <<>>) ->
    ok;
alert(Range, RangeArg, Msg) when is_list(Msg) ->
    alert(Range, RangeArg, list_to_binary(Msg));
alert(Range, _RangeArg, Msg) when is_binary(Msg) ->
    case Range of
        world ->
            role_group:pack_send(world, 12741, {Msg});
        _ ->
            role:pack_send(Range, 12741, {Msg})
    end.

%% @doc 通知弹出背包已满窗口
-spec open_bag_full(#role{}) -> ok.
open_bag_full(#role{pid = RolePid}) ->
    role:pack_send(proxy, RolePid, 10530, {}),
    ok.

%% @doc 全服公告
%% @spec 详细参数看broadcast/4
broadcast(_BroadcastType, <<>>) -> ok;
broadcast(BroadcastType, Msg) ->broadcast(world, undefined, BroadcastType, Msg).
%%            地图对应参数         世界，不用参数
%% Range =    [map    ]  [world]     [team]     [guild]  level
%% RangeArg = [MapPid ]  [undefined] [TeamPid]  []
%% BroadcastType = rumor | rumor_top | rumor_left_top | sys | sys_top | sys_left_top | sys_guild | sys_team
%% @doc 公告
%% broadcast(world, undefined, rumor, ?T("传闻")).
%% broadcast(map, MapPid, sys, ?T("系统")).
broadcast(Range, RangeArg, BroadcastType, Msg) when is_list(Msg) ->
    broadcast(Range, RangeArg, BroadcastType, list_to_binary(Msg));
broadcast(Range, RangeArg, BroadcastType, Msg) ->
    Code = broadcast_code(BroadcastType),
    Data = {[], Code, 0, Msg, date:unixtime()},
    case Range of
        world when is_integer(RangeArg) ->
            notice_mgr:info({delay_notice, RangeArg, Data});
        world ->
            case is_need_add(RangeArg) of
                true -> erlang:send(say_mgr, {say, ?say_channel_world, Data});
                false -> ok
            end,
            role_group:pack_send(world, 12761, Data);
        {channel, Channel} ->
            role_group:pack_send({channel, Channel}, 12761, Data);
        role ->
            case is_list(RangeArg) of
                true -> [role:pack_send(TmpArg, 12761, Data) || TmpArg<-RangeArg];
                false -> role:pack_send(RangeArg, 12761, Data)
            end;
        guild ->
            case RangeArg of
                {GPid, true} when is_pid(GPid) -> guild:info(GPid, {say, Data, true});
                _ -> guild_member:pack_send(RangeArg, all, 12761, Data) 
            end;
        _ ->
            ok
    end.

is_need_add(RangeArg) ->
    (RangeArg==sys)orelse(RangeArg==sys_top).


broadcast_code(L) when is_list(L) ->
    F = fun(Label, Sum) ->
        Sum bor broadcast_code(Label)
    end,
    lists:foldl(F, [], 0);
broadcast_code(rumor            ) -> ?say_channel_rumor         ;
broadcast_code(rumor_top        ) -> ?say_channel_rumor_top     ;
broadcast_code(rumor_left_top   ) -> ?say_channel_rumor_left_top;
broadcast_code(sys              ) -> ?say_channel_sys           ;
broadcast_code(sys_top          ) -> ?say_channel_sys_top       ;
broadcast_code(sys_left_top     ) -> ?say_channel_sys_left_top  ;
broadcast_code(sys_guild        ) -> ?say_channel_sys_guild     ;
broadcast_code(sys_team         ) -> ?say_channel_sys_team      ;
broadcast_code(world) -> ?say_channel_world + ?say_channel_sys_top;
broadcast_code(BroadcastType    ) ->
    case is_integer(BroadcastType) of
        true -> BroadcastType;
        false -> 0
    end.

%% broadcast_interval(Flag, Notice, CD) -> void
%% Flag = term 公告标识,用来确认CD时间,只要不重复就好了.
%% Notice = binary()
%% CD = integer()       秒
%% 带cd的公告
broadcast_interval(_Flag, <<>>, _CD) -> ok;
broadcast_interval(Flag, Notice, CD) ->
    case catch ?gs_call(drop_mgr, {notice_interval, Flag, CD}) of
        {ok, true} ->
            notice:broadcast(rumor_left_top, Notice);
        _Other ->
            ignore
    end.
