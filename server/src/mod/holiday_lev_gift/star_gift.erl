%%----------------------------------------------------
%% 星级限时礼包
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_gift).
-export([
    init/0
    ,login/1
    ,info/1
    ,time_check/2
    ,fire/2
    ,buy/2
]).
-include("common.hrl").
-include("role.hrl").
-include("lev_gift.hrl").
-include("activity.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("item.hrl").

-define(star_gift_partner_star, 1).
-define(star_gift_role_lev, 2).
-define(star_gift_holy_eqm, 3).

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
-spec init() -> #m_star_gift{}.
init() -> #m_star_gift{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Now = date:unixtime(),
    set_time(Role, Now),
    set_ico(Role),
    {ok, Role}.

set_ico(#role{m_star_gift = #m_star_gift{gifts = []}}) -> ok;
set_ico(#role{m_star_gift = #m_star_gift{gifts = List}}) ->
    EndTime = lists:max([EndTimeT || {_Id, _GiftId, EndTimeT} <- List]),
    activity_self:set_activity(?activity_login_star_gift, ?activity_status_start, [EndTime]).

%% @doc 请求礼包信息
-spec info(#role{}) -> ok.
info(Role) ->
    push_info(Role).

%% @doc 定时器处理
-spec time_check(#role{}, pos_integer()) -> {ok, #role{}}.
time_check(Role = #role{m_star_gift = StarGift = #m_star_gift{gifts = List}}, Id) ->
    NewList = lists:keydelete(Id, 1, List),
    do_close(NewList),
    case NewList == [] of
        true ->
            activity_self:set_activity(?activity_login_star_gift, ?activity_status_end, [0]);
        _ ->
            ok
    end,
    push_info(Role),
    {ok, Role#role{m_star_gift = StarGift#m_star_gift{gifts = NewList}}}.

%% @doc 触发处理
-spec fire(#role{}, tuple()) -> #role{}.
fire(Role, #evt_partner_star{star = Star}) ->
    case star_gift_data:get_gift_id({star, Star}) of
        undefined -> Role;
        GiftId ->
            do_add_gift(Role, GiftId)
    end;
fire(Role, #evt_levup{lev = Lev}) ->
    case star_gift_data:get_gift_id({lev, Lev}) of
        undefined -> Role;
        GiftId ->
            do_add_gift(Role, GiftId)
    end;
fire(Role, #evt_get_item{base_id = BaseId}) ->
    case item_data:get(BaseId) of
        #item_base{type = Type} ->
            case lists:member(Type, ?all_partner_holy_eqm_type) of
                true ->
                    GiftList = star_gift_data:gift_type_cond(?star_gift_holy_eqm),
                    case item_data:get_star_jie(BaseId) of
                        {Star, Jie} ->
                            case check_holy_eqm_cond(GiftList, Star, Jie) of
                                undefined -> Role;
                                GiftId ->
                                    do_add_gift(Role, GiftId)
                            end;
                        _ -> Role
                    end;
                _ -> Role
            end;
        _ -> Role
    end;
fire(Role, _Evt) ->
    Role.

check_holy_eqm_cond([], _, _) ->
    undefined;
check_holy_eqm_cond([{{holy_eqm,[MinStar,MaxStar],[MinJie, MaxJie]}, GiftId} | Other], Star, Jie) ->
    case Star >= MinStar andalso Star =< MaxStar andalso Jie >= MinJie andalso Jie =< MaxJie of
        true -> GiftId;
        _ -> check_holy_eqm_cond(Other, Star, Jie)
    end;
check_holy_eqm_cond([_ | Other], Star, Jie) ->
    check_holy_eqm_cond(Other, Star, Jie).

%% @doc 星级礼包直购
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role= #role{m_star_gift = StarGift = #m_star_gift{gifts = List}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case star_gift_data:get_gift_id_by_package_id(PackageId) of
        undefined -> {ok, Role};
        GiftId ->
            case [{IdT, GiftIdT, EndTimeT} || {IdT, GiftIdT, EndTimeT} <- lists:keysort(3, List), GiftIdT == GiftId] of
                [{Id, GiftId, EndTime} | _] ->
                    Award = star_gift_data:get_award(GiftId),
                    Gain = format:val_to_gain(Award, star_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_星级养成礼"), util:fbin(?T("星级礼包直购,礼包id:~w 充值id:~w"), [Id, PackageId])),
                            Other = lists:delete({Id, GiftId, EndTime}, List),
                            do_close(Other),
                            role:unset_timer({star_gift, Id}),
                            NewStarGift = StarGift#m_star_gift{gifts = Other},
                            NewRole0 = NRole#role{m_star_gift = NewStarGift},
                            Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                            Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                            NewRole = role_trigger:fire(Evts, NewRole0),
                            push_info(NewRole),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("星级礼包未到开启条件无法激活，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end
    end.

do_add_gift(Role = #role{pid = RolePid, m_star_gift = StarGift = #m_star_gift{next_id = Id, gifts = List}}, GiftId) ->
    Now = date:unixtime(),
    AddTime = star_gift_data:get_add_time(GiftId),
    NewList = [{Id, GiftId, Now + AddTime} | List],
    activity_self:set_activity(?activity_login_star_gift, ?activity_status_start, [Now + AddTime]),
    set_time(Id, Now + AddTime, Now),
    push_info(NewList),
    case lists:keymember(GiftId, 2, List) of
        true ->
            ok;
        _ ->
            push_add_info(GiftId, RolePid)
    end,
    Role#role{m_star_gift = StarGift#m_star_gift{next_id = Id + 1, gifts = NewList}}.

set_time(#role{m_star_gift = #m_star_gift{gifts = List}}, Now) ->
    set_time(List, Now);
set_time([], _Now) -> ok;
set_time([{Id, _GiftId, EndTime} | List], Now) ->
    set_time(Id, EndTime, Now),
    set_time(List, Now).
set_time(Id, EndTime, Now) ->
    Time = max(1, EndTime - Now),
    role:set_ms_timer({star_gift, Id}, Time * 1000, {?MODULE, time_check, [Id]}).

%% 活动关闭
do_close(#role{m_star_gift = #m_star_gift{gifts = L}}) -> do_close(L);
do_close([]) -> activity_self:set_activity(?activity_login_star_gift, ?activity_status_end, [0]);
do_close(_) -> ok.

push_info(#role{m_star_gift = #m_star_gift{gifts = List}}) ->
    push_info(List);
push_info([]) ->
    sys_conn:pack_send(21210, {[]}),
    do_close([]);
push_info(List) ->
    Now = date:unixtime(),
    PushInfo = to_push_info(lists:reverse(lists:keysort(3, List)), [], Now),
    sys_conn:pack_send(21210, {PushInfo}).
to_push_info([], L, _Now) -> L;
to_push_info(List = [{_Id, GiftId, EndTime} | _], L, Now) ->
    GiftList = [Data || Data = {_, GiftIdT, _} <- List, GiftIdT == GiftId],
    Num = length(GiftList),
    to_push_info(List -- GiftList, [{GiftId, Num, max(1, EndTime - Now)} | L], Now).

%% 推送新增了礼包
push_add_info(GiftId, RolePid) ->
    role:pack_send(proxy, RolePid, 21211, {GiftId}).