%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 等级好礼
%%% <ol>
%%% <li>等级好礼</li>
%%% <li>领取完等级礼包后，开启限时礼包</li>
%%% </ol>
%%% @end
%%% Created : 25 Aug 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(lev_gift).

%% API
-export([
    init/0
    ,login/1
    ,level_up/1
    ,gifts_info/1
    ,reward/2
    ,get_lev_gift_status/1
]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("lev_gift.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("log.hrl").
-include("holiday.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-export([gm_reset/1]).

%% @doc 重置等级礼包
-spec gm_reset(#role{}) -> {ok, #role{}}.
gm_reset(Role) ->
    {ok, Role#role{m_lev_gift = init()}}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_lev_gift{}.
init() -> #m_lev_gift{}.

%% @doc 登录
login(Role) ->
    NewRole = util:if_true(check_open(), do_ref_lev_gift(Role), Role),
    holiday:push_bid_can_reward(NewRole, ?hd_93002_lev_gift),
    {ok, NewRole}.

do_ref_lev_gift(Role = #role{lev = Lev, m_lev_gift = MLevGift = #m_lev_gift{gifts = L}}) ->
    Fun = fun({Id, NeedLev}, Acc) ->
        case lists:keyfind(Id, 1, L) of
            {_, ?lev_gift_stauts_none} when Lev >= NeedLev ->
                [{Id, ?lev_gift_stauts_reward}|Acc];
            {Id, Status} ->
                [{Id, Status}|Acc];
            _ ->
                Status = util:if_true(Lev >= NeedLev, ?lev_gift_stauts_reward, ?lev_gift_stauts_none),
                [{Id, Status}|Acc]
        end
          end,
    NewL = lists:foldl(Fun, [], lev_gift_data:lev_list()),
    Role#role{m_lev_gift = MLevGift#m_lev_gift{gifts = NewL}}.

%% @doc 升级
-spec level_up(#role{}) -> #role{}.
level_up(Role) ->
    case check_open() of
        false ->
            Role;
        _ ->
            NewRole = do_ref_lev_gift(Role),
            push_lev_gift_info(NewRole),
            NewRole
    end.

%% @doc 礼包信息
-spec gifts_info(#role{}) -> ok.
gifts_info(Role) ->
    case check_open() of
        true ->
            push_lev_gift_info(Role);
        _ ->
            notice:alert(?T("活动未开启"))
    end.

%% @doc 礼包信息
-spec reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
reward(Role = #role{m_lev_gift = MLevGift = #m_lev_gift{gifts = L}}, Id) ->
    case check_can_reward(L, Id) of
        {false, Msg} ->
            {false, Msg};
        {ok, Count} ->
            Lock = {lev_gift_reward, Id},
            case sys_env:lock(Lock) of          % 加锁
                true ->
                    Award = lev_gift_data:get_award(Id),
                    Gain = format:val_to_gain(Award, lev_gift_reward),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_开服限量等级礼包"), util:fbin(?T("领取等级礼包~w"), [Id])),
                            lev_gift_mgr:cast({get_reward, Id}),
                            ets:insert(lev_gift, {Id, Count +1}),
                            sys_env:unlock(Lock), % 解锁
                            dets:insert(lev_gift, {Id, Count +1}),
                            NewL = lists:keyreplace(Id, 1, L, {Id, ?lev_gift_stauts_finish}),
                            NewMLevGift = MLevGift#m_lev_gift{gifts = NewL},
                            NewRole = NRole#role{m_lev_gift = NewMLevGift},
                            push_lev_gift_info(NewRole),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            lev_gift_mgr:cast({get_reward_false, Id}),
                            {false, Msg}
                    end;
                _ ->
                    sys_env:unlock(Lock), % 解锁
                    {false, ?T("领取失败,请重新尝试")}
            end
    end.
check_can_reward(L, Id) ->
    case check_open() of
        true ->
            case lists:keyfind(Id, 1, L) of
                {_, ?lev_gift_stauts_finish} ->
                    {false, ?T("奖励已领取")};
                {_, ?lev_gift_stauts_none} ->
                    {false, ?T("未达成领取条件")};
                {_, ?lev_gift_stauts_reward} ->
                    Count = lev_gift_mgr:get_count(Id),
                    MaxCount = lev_gift_data:get_max_count(Id),
                    case Count >= MaxCount of
                        true ->
                            {false, ?T("该奖励已领完")};
                        _ ->
                            {ok, Count}
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 判断活动是否开启
check_open() ->
    case holiday_lib:get_open_holiday(?hd_93002_lev_gift) of
        undefined ->
            false;
        _ ->
            true
    end.

push_lev_gift_info(#role{m_lev_gift = #m_lev_gift{gifts = L}}) ->
    PushInfo = [{Id, Status, lev_gift_mgr:get_count(Id)} || {Id, Status} <- L],
    sys_conn:pack_send(21200, {PushInfo}).

get_lev_gift_status(#role{m_lev_gift = #m_lev_gift{gifts = L}}) ->
    Fun = fun({Id, Status}) ->
        case Status == ?lev_gift_stauts_reward of
            true ->
                Count = lev_gift_mgr:get_count(Id),
                MaxCount = lev_gift_data:get_max_count(Id),
                case Count >= MaxCount of
                    true ->
                        false;
                    _ ->
                        true
                end;
            _ ->
                false
        end
    end,
    lists:any(Fun, L).
