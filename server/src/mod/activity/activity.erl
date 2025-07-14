%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 活跃度
%%% @end
%%% Created : 11 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(activity).

%% API
-export([
         box/1
         , reward/2
         , zero_flush/1
         , five_flush/1
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 活跃宝箱
-spec box(#role{}) -> list().
box(Role) ->
    var:get_var(Role, day, ?var_day_activity_box, []).

%% @doc 领取活跃宝箱
-spec reward(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
reward(Role = #role{assets = #assets{activity = Activity}}, Actvty) ->
    case Activity >= Actvty of
        true ->
            BoxL = box(Role),
            case lists:member(Actvty, BoxL) of
                false ->
                    case activity_data:get(Actvty) of
                        Rewards = [_ | _] ->
                            Gains = format:val_to_gain(Rewards, make_activity),
                            case role_gain:do_notice(Role, Gains, #gain_loss_opts{type = ?gain_notice_show}) of
                                {ok, GainRole} ->
                                    NewBoxL = [Actvty | BoxL],
                                    NewRole = var:set_var(GainRole, day, ?var_day_activity_box, NewBoxL),
                                    log:log_gain(Gains, Role, NewRole, ?log_activity, util:fbin("活跃宝箱=~w", [Actvty])),
                                    {ok, NewRole};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("无法领取活跃宝箱")}
                            end;
                        _ ->
                            {false, ?T("没有可以领取的活跃宝箱")}
                    end;
                true ->
                    {false, ?T("已领取过此活跃宝箱奖励")}
            end;
        false ->
            {false, ?T("活跃度未达到领取条件")}
    end.

%% @doc 0点刷新，重置活跃度
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{assets = Assets}) ->
    NewRole = Role#role{assets = Assets#assets{activity = 0}},
    role_lib:push_assets(NewRole, [activity]),
    NewRole.

%% @doc 5点刷新，重置活跃度
-spec five_flush(#role{}) -> #role{}.
five_flush(Role = #role{assets = Assets}) ->
    NewRole = Role#role{assets = Assets#assets{activity = 0}},
    role_lib:push_assets(NewRole, [activity]),
    NewRole.

%%%===================================================================
%%% Internal functions
%%%===================================================================
