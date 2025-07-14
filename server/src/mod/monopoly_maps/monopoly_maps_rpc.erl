%%----------------------------------------------------
%%  大富翁
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_maps_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("monopoly_maps.hrl").
-include("var.hrl").
-include("trigger.hrl").

%%活动状态
handle(27400, {}, Role) ->
    monopoly_maps:push(Role, 27400),
    Ids = var:get_var(Role, other, ?var_other_monopoly_maps_fist, []),
    First = ?monopoly_maps_first_play,
    case lists:member(First, Ids) of
        true ->
            ok;
        _ ->
            case monopoly_maps_data:get_first(First) of
                AnswerList when is_list(AnswerList) ->
                    role:pack_send(27406, {First});
                _ ->
                    ok
            end
    end,
    NRole = role_trigger:fire(#evt_enter_monopoly{}, Role),
    {ok, NRole};

%%进入地图
handle(27401, {Id}, Role) ->
    case monopoly_maps:enter_map(Id, Role) of
        {ok, NewRole} ->
            Ids = var:get_var(Role, other, ?var_other_monopoly_maps_fist, []),
            First =
            case Id of
                1 ->
                    ?monopoly_maps_first_1;
                2 ->
                    ?monopoly_maps_first_2;
                3 ->
                    ?monopoly_maps_first_3;
                _ ->
                    ?monopoly_maps_first_4
            end,
            case lists:member(First, Ids) of
                true ->
                    ok;
                _ ->
                    case monopoly_maps_data:get_first(First) of
                        AnswerList when is_list(AnswerList) ->
                            role:pack_send(27406, {First});
                        _ ->
                            ok
                    end
            end,
            {ok, NewRole};
        _ ->
            ok
    end;

%%扔骰子
handle(27403, {Type, Num}, Role) ->
    role:send_buff_begin(),
    case monopoly_maps:dice(Type, Num, Role) of
        {ok, AddNum, NewPos, NewOldDevelop, NewEventType, StageId, GuildDevelop, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, AddNum, NewPos, NewOldDevelop, NewEventType, StageId, GuildDevelop}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, 0, 0, 0, 0, 0, 0}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("扔骰子失败"), 0, 0, 0, 0, 0, 0}}
    end;

%%触发事件
handle(27404, {ArgsList}, Role) ->
    role:send_buff_begin(),
    case monopoly_maps:trigger(ArgsList, Role) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, 0, 0, 0}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("触发事件失败"), 0, 0, 0}}
    end;

%%第一次对话答题
handle(27407, {Type, Answer}, Role) ->
    Ids = var:get_var(Role, other, ?var_other_monopoly_maps_fist, []),
    case lists:member(Type, Ids) of
        true ->
            {reply, {?false, ?T("你已经看过此次对话了")}};
        _ ->
            case monopoly_maps_data:get_first(Type) of
                AnswerList when is_list(AnswerList) ->
                    case lists:keyfind(Answer, 1, AnswerList) of
                        {_, Reward} when is_list(Reward) ->
                            Gain  = format:val_to_gain(Reward, monopoly_maps),
                            case role_gain:do_notice(Role, Gain) of
                                {ok, GainRole} ->
                                    NewRole = var:set_var(GainRole, other, ?var_other_monopoly_maps_fist, [Type | Ids]),
                                    log:log_gain(Gain, Role, GainRole, ?LS("大富翁第一次对话奖励"), ?LS("获得奖励")),
                                    {reply, {?true, <<>>}, NewRole};
                                _ ->
                                    {reply, {?false, ?T("领取奖励失败")}}
                            end;
                        _ ->
                            {reply, {?false, ?T("没有该选项")}}
                    end;
                _ ->
                    {reply, {?false, ?T("没有该选项")}}
            end
    end;

%% 大富翁buff情况
handle(27408, {StageId}, Role) ->
    monopoly_maps:push(Role, 27408, StageId),
    ok;

%% 大富翁战斗事件对方阵容信息
handle(27410, {StageId}, Role) ->
    case monopoly_maps:get_fight_information(Role, StageId) of
        {ok, Data, NewRole} ->
            {reply, Data, NewRole};
        _ ->
            {reply, {0, 0, <<>>, <<>>, 0, 0, 0, []}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
