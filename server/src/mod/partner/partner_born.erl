%%----------------------------------------------------
%% 英雄重生
%%
%% @author 
%%----------------------------------------------------
-module(partner_born).
-export([
    push/2
    ,born/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("var.hrl").

%% @doc 信息推送处理
-spec push(#role{}, PId::integer()) -> ok.
push(Role, PartnerId) ->
    DayNum = var:get_var(Role, day, ?var_day_partner_reborn_num, 0),
    EndTime = var:get_var(Role, timeout, {?var_time_out_partner_reborn_cd, PartnerId}, 0),
    sys_conn:pack_send(11067, {PartnerId, EndTime, DayNum}),
    ok.

%% @doc 英雄重生处理
-spec born(#role{}, PId::integer()) -> {ok, #role{}} | {false, binary()}.
born(Role = #role{partner_bag = PB = #partner_bag{partner_list = List}}, PartnerId) ->
    DayNum = var:get_var(Role, day, ?var_day_partner_reborn_num, 0),
    EndTime = var:get_var(Role, timeout, {?var_time_out_partner_reborn_cd, PartnerId}, 0),
    LimitPLev = partner_data:get_constant(born_limit_lev),
    DayMax = partner_data:get_constant(born_num),
    Now = date:unixtime(),
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            {false, ?T("英雄不存在")};
        _ when DayNum >= DayMax ->
            {false, ?T("今日重生次数已达上限")};
        _ when EndTime > Now ->
            {false, ?T("不要频繁重生同一位英雄哦！")};
        #partner{lev = PLev} when PLev =< 1 ->
            {false, ?T("1级的英雄无法重生哦")};
        #partner{lev = PLev} when PLev > LimitPLev ->
            {false, ?T("100级或以下的英雄才能重生")};
        #partner{end_time = ETime} when ETime > 0 ->
            {false, ?T("赋能英雄不可重生")};
        P = #partner{bid = Bid, lev = PLev, break_lev = BreakLev, type = Type, artifacts = Artifacts} ->
            ResonateIds = cystal_resonate:get_ids(Role),
            case lists:member(PartnerId, ResonateIds) of
                true ->
                    {false, ?T("水晶槽位英雄不可重生，请卸下再试")};
                false ->
                    List1 = partner_data:get_lev_get_item(PLev),
                    #partner_base_data{break_id = BreakId} = partner_data:get_base(Bid),
                    List2 = partner_data:get_break_get_item({Type, BreakId, BreakLev}),
                    AllList = item_lib:merge(List1, List2),
                    GL0 = format:val_to_gain(AllList, partner_decompose),
                    GL1 = 
                    case lists:keyfind(1, 1, Artifacts) of
                        {1, Item} -> [#gain{label = items_to_bag, val = [Item], flag = partner_decompose}];
                        _ -> []
                    end,
                    GL = GL0 ++ GL1,
                    case role_gain:do_notice(Role, GL) of 
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NewEndTime = Now + partner_data:get_constant(born_cd_time),
                            Role2 = var:set_var(Role1, day, ?var_day_partner_reborn_num, DayNum + 1),
                            Role3 = var:set_var(Role2, {timeout, NewEndTime}, {?var_time_out_partner_reborn_cd, PartnerId}, NewEndTime),
                            NewP = P#partner{lev = 1, break_lev = 0, artifacts = lists:keydelete(1, 1, Artifacts)},
                            NewP2 = partner_lib:calc_attr(Role3, NewP),
                            Newlist = lists:keystore(PartnerId, #partner.id, List, NewP2),
                            NewPB = PB#partner_bag{partner_list = Newlist},
                            NRole0 = Role3#role{partner_bag = NewPB},
                            NRole = cystal_resonate:fire(NRole0),
                            partner:push_ref_partner(NRole, NewP2),
                            partner_artifact:push_partner_artiface(NRole, NewP2),
                            push(NRole, PartnerId),
                            log:log_gain(GL, Role, NRole, ?LS("英雄重生"), util:fbin("英雄重生:id:~w;bid:~w:lev:~w,break_lev:~w", [PartnerId, Bid, PLev, BreakLev])),
                            {ok, NRole} 
                    end
            end
    end.

