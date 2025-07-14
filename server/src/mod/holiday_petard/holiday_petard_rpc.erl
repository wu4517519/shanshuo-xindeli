%%----------------------------------------------------
%% 花火大会
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_petard_rpc).
-export([handle/3]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_term_begins.hrl").

%% 获取花火大会基础数据
handle(27000, {}, Role) ->
    case holiday_petard:push(Role) of
        {ok, NewRole, EndTime, TotalScore, LevScore, NewPetardReward} ->
            {reply, {EndTime, TotalScore, LevScore, NewPetardReward}, NewRole};
        _ ->
            {reply, {0, 0, 0, []}}
    end;

%% 燃放烟花
handle(27001, {Id, 0}, _Role) ->
    {reply, {Id, ?false, ?T("数量不能为0"), ?false}};
handle(27001, {Id, Num}, Role) ->
    case holiday_petard:do_use_petard(Role, Id, Num) of
        {ok, NewRole, Flag, Msg} ->
            {reply, {Id, ?true, Msg, Flag}, NewRole};
        {false, Msg} ->
            {reply, {Id, ?false, Msg, ?false}}
    end;

%% (刷新)红包界面信息
handle(27002, {}, Role) ->
    case holiday_petard:red_packet_info(Role) of
        {ok, NewRole, ReturnInfo, TakeLength, MaxTakeLength} ->
            {reply, {ReturnInfo, TakeLength, MaxTakeLength}, NewRole};
        _ ->
            {reply, {[], 0, 0}}
    end;

%% 领取/查看红包
handle(27003, {Id}, Role) ->
    case holiday_petard:get_red_packet(Role, Id) of
        {false, Msg} ->
            {reply, {?false, Msg, [], Id, 0, 0, 0, <<>>, 0, 0}};
        {ok, NewRole, Msg, Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid} ->
            {reply, {?true, Msg, Mems, Id, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid}, NewRole}
    end;

%%%% 是否有红包可领
%%handle(27004, {}, Role) ->
%%    holiday_petard:push_red_packet(Role),
%%    ok;
%%
%%%% 是否有弹窗提示
%%handle(27005, {}, Role) ->
%%    case holiday_petard:send_notice(Role) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>}, NewRole};
%%        {false, Msg} ->
%%            {reply, {?false, Msg}}
%%    end;

%% 红包传闻信息
handle(27006, {}, Role) ->
    holiday_petard:push_red_packet_broadcast(Role),
    ok;

%% 领取积分进度奖励
handle(27007, {Id}, Role) ->
    case holiday_petard:get_petard_score_award(Role, Id) of
        {ok, NewRole} ->
            {reply, {?true, <<>>, Id}, NewRole};
        {false, Msg} ->
            {reply, {?false, Msg, Id}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
