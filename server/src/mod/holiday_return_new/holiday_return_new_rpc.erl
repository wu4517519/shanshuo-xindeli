%%----------------------------------------------------
%% 新版回归活动
%% @author wujinhan<947537249@qq.com>
%%-----------------------------------------------------
-module(holiday_return_new_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("holiday_return_new.hrl").

%% 基础信息
handle(27902, {}, Role) ->
    holiday_return_new:push(Role),
    ok;

%% 回归礼包基础信息
handle(27900, {}, Role) ->
    holiday_return_new:push_gift_info(Role),
    ok;

%% 领取回归礼包
handle(27901, {}, Role) ->
    case holiday_return_new:take_return_gift(Role) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 推送回归抽奖信息
handle(27903, {}, Role) ->
    holiday_return_new_lottery:push_draw_info(Role),
    ok;

%% 抽奖
handle(27904, {CostType}, Role) ->
        case role_misc:check_cd(rpc_27904, 1000) of
            true ->
                case holiday_return_new_lottery:lottery(Role, CostType) of
                    {ok, NRole} ->
                        {reply, {?true, <<>>}, NRole};
                    {false, Msg} ->
                        {reply, {?false, Msg}}
                end;
            _ ->
                {reply, {?false, ?T("操作过于频繁，请稍等几秒钟")}}
        end;

%% 回归任务信息
handle(27905, {}, Role) ->
    case holiday_return_new_feat:info(Role) of
        {ok, NRole, NewQuestList, EndTime, CampId} ->
            {reply, {NewQuestList, EndTime, CampId}, NRole};
        _ ->
            ok
    end;

%% 回归任务领取
handle(27907, {Id}, Role) ->
    case holiday_return_new_feat:finish(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 签到基础信息
handle(27908, {}, Role) ->
    holiday_return_new:push_sign_info(Role),
    ok;

%% 领取回归签到奖励
handle(27909, {Day}, Role) ->
    case holiday_return_new:take_sign_award(Role, Day) of
        {ok, NRole} ->
            {reply, {?true, <<>>, Day}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg, Day}}
    end;

%% (刷新)红包界面信息
handle(27910, {}, Role) ->
    case holiday_return_new_red_packet:red_packet_info(Role) of
        {ok, NewRole, ReturnInfo, TakeLength, MaxTakeLength} ->
            {reply, {ReturnInfo, TakeLength, MaxTakeLength}, NewRole};
        _ ->
            {reply, {[], 0, 0}}
    end;

%% 领取/查看红包
handle(27911, {Id}, Role) ->
    case holiday_return_new_red_packet:get_red_packet(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg, [], Id, 0, 0, 0, <<>>, 0, 0}};
        {ok, NewRole, Msg, Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid} ->
            {reply, {?true, Msg, Mems, Id, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid}, NewRole}
    end;

%% 红包传闻信息
handle(27913, {}, Role) ->
    holiday_return_new_red_packet:push_red_packet_broadcast(Role),
    ok;

%% 回归商店信息
handle(27914, {}, Role) ->
    holiday_return_new:get_exchange_info(Role),
    ok;

%% 回归商店购买
handle(27915, {Id}, Role) ->
    case holiday_return_new:take_exchange(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
