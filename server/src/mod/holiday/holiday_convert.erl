%%----------------------------------------------------
%% 置换
%%
%% @author 
%%----------------------------------------------------
-module(holiday_convert).
-export([
    convert/4
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("log.hrl").

%% 活动十星置换
-spec convert(#role{}, pos_integer(), pos_integer(), list()) -> {false, bitstring()} | {ok, #role{}}.
convert(Role = #role{}, PartnerId, TargetBid, Ids) ->
%%    case holiday_lib:get_open_holiday(Role, [?hd_3027_func_partner_convert, ?hd_93027_func_partner_convert, ?hd_993027_func_partner_convert]) of
%%        #holiday{} ->
            case check_ids(Role, PartnerId, Ids) of
                {false, Msg} ->
                    {false, Msg};
                {ok, P = #partner{bid = SrcBid, star = Star, camp_type = CampType}, LossPartners, RestPartnerList, AddLists, AddItems} ->
                    case holiday_convert_data:get_group({CampType, Star}) of
                        {SrcGroupId, TargetGroupId} ->
                            SrcGroupList = holiday_convert_data:src_group_list(SrcGroupId),
                            TargetGroupList = holiday_convert_data:target_group_list(TargetGroupId),
                            case lists:member(SrcBid, SrcGroupList) andalso lists:member(TargetBid, TargetGroupList) of
                                _ when SrcBid =:= TargetBid ->
                                    {false, ?T("不能置换成相同英雄哟")};
                                true ->
                                    case holiday_convert_data:get_loss({CampType, Star}) of
                                        {ExpendNum, LossCfg} when is_integer(ExpendNum) andalso is_list(LossCfg) ->
                                            case check_expend(LossPartners, TargetBid, ExpendNum) of
                                                {false, Msg} ->
                                                    {false, Msg};
                                                _ ->
                                                    Loss = format:val_to_loss(LossCfg, partner_holiday_convert),
                                                    Gain = format:val_to_gain(AddLists ++ AddItems, partner_decompose),
                                                    case role_gain:do_notice(Role, Loss ++ Gain) of
                                                        {ok, NRole} ->
                                                            PartnerIds = [{IdT, BidT, LevT, StarT, BreakT}||#partner{id = IdT, bid = BidT, star = StarT, lev = LevT, break_lev = BreakT}<- LossPartners],
                                                            log:save(partner_convert, {NRole, util:fbin(?T("活动置换目标英雄bid:~w, 消耗主英雄bid:~w,id:~w, 星级:~w, 消耗伙伴id:~w"), [TargetBid, SrcBid, PartnerId, Star, PartnerIds])}),
                                                            log:log_gain(Loss ++ Gain, Role, NRole, ?LS("运营活动_置换活动"), util:fbin(?T("活动置换目标英雄bid:~w, 消耗主英雄bid:~w,id:~w 星级:~w"), [TargetBid, SrcBid, PartnerId, Star])),
                                                            log:save(join, {NRole, ?LS("功能玩法"), ?LS("活动置换")}),
                                                            partner:holiday_convert_partner(NRole, P, TargetBid, RestPartnerList, Ids);
                                                        {false, #loss{msg = Msg}} ->
                                                            {false, Msg};
                                                        {false, #gain{msg = Msg}} ->
                                                            {false, Msg}
                                                    end
                                            end;
                                        _ ->
                                            {false, ?T("消耗有误，无法置换")}
                                    end;
                                _ ->
                                    {false, ?T("本英雄不能置换")}
                            end;
                        _ ->
                            {false, ?T("该英雄不能置换")}
                    end
%%            end;
%%        _ ->
%%            {false, ?T("活动尚未开启")}
    end.

check_ids(Role = #role{partner_bag = #partner_bag{partner_list = List}}, PartnerId, Ids) ->
    case get_partners(List, Ids, []) of
        {false, Msg} ->
            {false, Msg};
        {ok, LossPartners, RestList} ->
            case partner:is_lock(Role, [PartnerId | Ids], [?partner_lock_type_1, ?partner_lock_type_2]) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    case partner:check_formation_id(Role, [PartnerId | Ids]) of
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            case lists:keytake(PartnerId, #partner.id, RestList) of
                                {value, #partner{end_time = EndTime}, _Other} when EndTime =/= 0 ->
                                    {false, ?T("赋能英雄不能置换")};
                                {value, P, NewRestList} ->
                                    {ok, AddLists, AddItems} = partner_decompose:partner_decompose_info(Role, Ids, [], []),
                                    {ok, P, LossPartners, NewRestList, AddLists, AddItems};
                                _ ->
                                    {false, ?T("该英雄不存在")}
                            end
                    end
            end
    end.

check_expend(LossPartners, TargetBid, ExpendNum) ->
    L = [P || P = #partner{bid = BidT, star = StarT} <- LossPartners, StarT == 5, TargetBid == BidT],  %% 只消耗5星英雄
    case length(L) =/= length(LossPartners) orelse length(L) =/= ExpendNum of
        true ->
            {false, ?T("消耗英雄数量有误")};
        _ ->
            ok
    end.

get_partners(List, [], L) -> {ok, L, List};
get_partners(List, [Id | Ids], L) ->
    case lists:keytake(Id, #partner.id, List) of
        {value, #partner{end_time = EndTime}, _Other} when EndTime =/= 0 ->
            {false, ?T("赋能英雄不能作为置换材料")};
        {value, P, Other} ->
            get_partners(Other, Ids, [P|L]);
        _ ->
            {false, ?T("参数错误 找不到该英雄")}
    end.