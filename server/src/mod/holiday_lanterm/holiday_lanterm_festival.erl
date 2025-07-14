%%----------------------------------------------------
%% 元宵灯会活动处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lanterm_festival).
-export([
    init/0
    ,info/1
    ,award_info/2
    ,do_award/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_lanterm.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 初始化
-spec init() -> #m_lanterm_festival{}.
init() -> #m_lanterm_festival{}.

%% @doc 请求元宵灯会基础信息
-spec info(#role{}) -> {ok, pos_integer(), list(), #role{}} | {false, binary()}.
info(Role = #role{m_lanterm_festival = MLantermFestival = #m_lanterm_festival{all_num = AllNum,camp_id = CampId}}) ->
    case check_open() of
        {CampId, _SrvDay, _} ->
            AllIds = holiday_lanterm_festival_data:list(),
            PushIds = [{Id, util:if_true(AllNum >= NeedNum, ?true, ?false)} || {Id, NeedNum}<- AllIds],
            {ok, AllNum, PushIds, Role};
        {NewCampId, _SrvDay, _} ->
            NewMLantermFestival =
            case CampId == 0 of
                true ->
                    #m_lanterm_festival{camp_id = NewCampId};
                _ ->
                    #m_lanterm_festival{camp_id = NewCampId, old_data = [{CampId, MLantermFestival}]}
            end,
            AllIds = holiday_lanterm_festival_data:list(),
            PushIds = [{Id, util:if_true(0 >= NeedNum, ?true, ?false)} || {Id, NeedNum}<- AllIds],
            NewRole = Role#role{m_lanterm_festival = NewMLantermFestival},
            {ok, AllNum, PushIds, NewRole};
        {false, Msg} ->
            notice:alert(Msg),
            {false, Msg}
    end.

%% @doc 元宵灯会奖池信息
-spec award_info(#role{}, pos_integer()) -> {ok, pos_integer(), list()} | {false, binary()}.
award_info(Role = #role{m_lanterm_festival = #m_lanterm_festival{all_count = AllCount}}, Id) ->
    case check_open2(Role, Id, false) of
        {ok, RandList, _} ->
            PushList = [{IdT, Status} || {IdT, _Pro, _MustNoCount, Status} <- RandList],
            Count = list_util:keyfind(Id, AllCount, 0),
            {ok, Count, PushList};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 灯会抽奖
-spec do_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
do_award(Role = #role{m_lanterm_festival = MLantermFestival = #m_lanterm_festival{all_num = AllNum, all_count = AllCount, award_list = AwardList}}, Id) ->
    case check_open2(Role, Id, true) of
        {ok, RandListT, Name} ->
            Count = list_util:keyfind(Id, AllCount, 0),
            case holiday_lanterm_festival_data:get_expend({Id, Count+1}) of
                NumT when is_integer(NumT) orelse Id == 4 ->
                    ExpendIdT = holiday_lanterm_festival_data:get_constant(awards_expend_items),
                    {ExpendId, ExpendNum} = util:if_true(Id == 4, holiday_lanterm_festival_data:get_constant(awards_4_expend), {ExpendIdT, NumT}),
                    Loss = format:val_to_loss([{ExpendId, ExpendNum}], holiday_item),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            RandList = [{IdT, Pro} || {IdT, Pro, MustNoCount, Status} <- RandListT, Status == ?false andalso Count >= MustNoCount],
                            {AwardId, _} = util:rand_list(RandList, 2),
                            {ItemId, ItemNum} = holiday_lanterm_festival_data:get_award(AwardId),
                            Gain = format:val_to_gain([{ItemId, ItemNum}], do_award_expend),
                            case role_gain:do_notice(NRole, Gain) of
                                {ok, NRole2} ->
                                    log:log_gain(Loss ++ Gain, Role, NRole2, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("灯会抽奖 ~w", [{Id, Count}])),

                                    NewAllCount = lists:keystore(Id, 1, AllCount, {Id, Count+1}),

                                    AwardList2 = list_util:keyfind(Id, AwardList, []),
                                    OldAwardCount = list_util:keyfind(AwardId, AwardList2, 0),
                                    NewAwardList2 = lists:keystore(AwardId, 1, AwardList2, {AwardId, OldAwardCount+1}),
                                    NewAwardList = lists:keystore(Id, 1, AwardList, {Id, NewAwardList2}),

                                    NewAllNum = AllNum + ExpendNum,

                                    NewMLantermFestival = MLantermFestival#m_lanterm_festival{all_num = NewAllNum, all_count = NewAllCount, award_list = NewAwardList},
                                    role:redirect(self(), 24802, {Id}),
                                    {ok, NRole2#role{m_lanterm_festival = NewMLantermFestival}};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("该奖池没有剩余奖励了")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% 判断活动是否开启
check_open() ->
    case sys_env:get('holiday_lantern_festival') of
        {CampId, SrvDay} ->
            case holiday_lib:get_open_holiday([?hd_3015_func_lantern_festival, ?hd_93015_func_lantern_festival, ?hd_993015_func_lantern_festival]) of
                #holiday{camp_id = CampId, title = Name} ->
                    {CampId, max(SrvDay, 7), Name};
                _ ->
                    {false, ?T("活动未开启")}
            end;
        _ ->
            {false, ?T("活动未准备")}
    end.

%% 判断奖池是否开启
check_open2(#role{m_lanterm_festival = #m_lanterm_festival{all_num = AllNum, award_list = AwardList}}, Id, Flag) ->
    AllIds = holiday_lanterm_festival_data:list(),
    case check_open() of
        {_, SrvDay, Name} ->
            case lists:keyfind(Id, 1, AllIds) of
                {Id, NeedNum} when AllNum >= NeedNum orelse Flag == false ->
                    AllList = holiday_lanterm_festival_data:get_rand_info(Id),
                    AwardList2 = list_util:keyfind(Id, AwardList, []),
                    Fun = fun({IdT, Pro, MustNoCount, LimitCount, MinOpenDay, MaxOpenDay}, Acc) ->
                        case SrvDay >= MinOpenDay andalso SrvDay =< MaxOpenDay of
                            true ->
                                MyCount = list_util:keyfind(IdT, AwardList2, 0),
                                Status = util:if_true(LimitCount>0 andalso MyCount >= LimitCount, ?true, ?false),
                                [{IdT, Pro, MustNoCount, Status}|Acc];
                            _ ->
                                Acc
                        end
                          end,
                    PushList = lists:foldl(Fun, [], AllList),
                    {ok, PushList, Name};
                _ ->
                    {false, ?T("未激活该奖池")}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

