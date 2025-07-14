%%----------------------------------------------------
%% 合服投票版本转换
%%
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(voting_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("voting.hrl").

%% 合服投票版本转换
do(Data = #voting{ver = ?VOTING_VER, voting_list = VotingList}) ->
    NewVotingList = [do_voting_list(VotingSingle) || VotingSingle = #voting_detail{} <- VotingList],
    NewData = Data#voting{voting_list = NewVotingList},
    {ok, NewData};
do(_) ->
    {false, ?T("合服投票数据转换失败")}.

%%具体投票情况版本转换
do_voting_list(Data = #voting_detail{ver = ?VOTING_DETAIL_VER}) ->
    Data;
do_voting_list(Data) ->
    ?ERR("具体投票情况版本转换失败"),
    Data.

