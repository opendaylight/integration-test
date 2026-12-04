*** Settings ***
Documentation       Test suite for testing MD-SAL netty replication functionality

Library             SSHLibrary
Resource            ${CURDIR}/../../../libraries/NettyReplication.robot
Resource            ${CURDIR}/../../../libraries/KarafKeywords.robot
Resource            ${CURDIR}/../../../libraries/ClusterManagement.robot
Resource            ${CURDIR}/../../../libraries/SetupUtils.robot
Resource            ${CURDIR}/../../../libraries/TemplatedRequests.robot
Resource            ${CURDIR}/../../../libraries/CarPeople.robot
Resource            ${CURDIR}/../../../libraries/WaitForFailure.robot
Resource            ${CURDIR}/../../../libraries/Utils.robot

Suite Setup         Setup_Suite
Test Setup          Setup_Test
Test Teardown       Teardown_Test

Default Tags        3node    critical    netty-replicate


*** Variables ***
${CARPEOPLE_DEV_FOLDER}             ${CURDIR}/../../../variables/carpeople/crud
${LARGE_DATA_ITEMS}                 ${3000}
${LARGE_DATA_PADDING_LENGTH}        ${1000}
${ADDITIONAL_SOURCE_NODE_INDEX}     ${3}
@{MULTIPLE_SINK_NODES_INDEXES}      ${2}    ${3}


*** Test Cases ***
Replicate_Config_Addition
    [Documentation]    Adding new configuration on source node should be replicated on sink node.
    NettyReplication.Setup_Netty_Replication
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}

Replicate_Config_Update
    [Documentation]    Updating existing configuration on source node should be replicated on sink node.
    NettyReplication.Setup_Netty_Replication
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}    iter_j_offset=${0}
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}    iter_j_offset=${5}

Replicte_Config_Deletion
    [Documentation]    Updating existing configuration on source node should be replicated on sink node.
    NettyReplication.Setup_Netty_Replication
    &{mapping} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}
    Delete_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people

Replicate_Multiple_Changes_to_Config
    [Documentation]    CRUD configuration changes done on source node should be replicated on sink node.
    NettyReplication.Setup_Netty_Replication
    &{mapping_1} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}    iter_j_offset=${0}
    &{mapping_2} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${7}    iter_j_offset=${0}
    &{mapping_2_updated} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${7}    iter_j_offset=${2}
    Delete_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people

Replicate_Multiple_Changes_to_Multiple_Sinks
    [Documentation]    CRUD configuration changes done on source node should be replicated on multiple sink nodes.
    NettyReplication.Setup_Netty_Replication
    ...    source_member_index=${DEFAULT_NETTY_SOURCE_NODE_INDEX}
    ...    sink_members_indexes=@{MULTIPLE_SINK_NODES_INDEXES}
    &{mapping_1} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    sink_node_indexes=${MULTIPLE_SINK_NODES_INDEXES}
    ...    iterations=${5}
    ...    iter_j_offset=${0}
    &{mapping_2} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    sink_node_indexes=${MULTIPLE_SINK_NODES_INDEXES}
    ...    iterations=${7}
    ...    iter_j_offset=${0}
    &{mapping_2_updated} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    sink_node_indexes=${MULTIPLE_SINK_NODES_INDEXES}
    ...    iterations=${8}
    ...    iter_j_offset=${2}
    Delete_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people

Sink_Catch_Up_To_Changes_After_Opening_Connection
    [Documentation]    After opening sink part of connection, sink should catch up to changes made on the source node, which were made before opening connection.
    NettyReplication.Open_Source_Connection
    &{mapping} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    sink_node_indexes=@{EMPTY}    iterations=${5}
    ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member
    ...    member_index=${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    Verify_Config_Is_Not_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    session=${netty_sink_session_alias}
    ...    wait_time=5s
    NettyReplication.Open_Sink_Connection
    Verify_Config_Is_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    session=${netty_sink_session_alias}
    ...    iterations=${5}

Sink_Catch_Up_To_Initial_Data_Over_1_MiB
    [Documentation]    Initial data larger than one maximum-size replication message (1 MiB),
    ...    written on the source before the sink connects, should be fully replicated to the sink.
    NettyReplication.Open_Source_Connection
    ${padding} =    BuiltIn.Evaluate    "x" * ${LARGE_DATA_PADDING_LENGTH}
    &{mapping} =    BuiltIn.Create_Dictionary    PADDING=${padding}
    ${netty_source_session_alias} =    Resolve_Http_Session_For_Member
    ...    member_index=${DEFAULT_NETTY_SOURCE_NODE_INDEX}
    TemplatedRequests.Put_As_Json_Templated
    ...    ${CARPEOPLE_DEV_FOLDER}/people-large
    ...    mapping=${mapping}
    ...    session=${netty_source_session_alias}
    ...    iterations=${LARGE_DATA_ITEMS}
    ...    http_timeout=60
    Verify_Config_Is_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people-large
    ...    session=${netty_source_session_alias}
    ...    mapping=${mapping}
    ...    iterations=${LARGE_DATA_ITEMS}
    ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member
    ...    member_index=${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    Verify_Config_Is_Not_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people-large
    ...    session=${netty_sink_session_alias}
    ...    wait_time=5s
    NettyReplication.Open_Sink_Connection
    Verify_Config_Is_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people-large
    ...    session=${netty_sink_session_alias}
    ...    mapping=${mapping}
    ...    iterations=${LARGE_DATA_ITEMS}
    ...    retries=20x

Reconnect_After_Lost_Connection
    [Documentation]    Test if sink sucessfuly reconnects after lost connection and if changes made during lost connection are present on reconnected sink's datastore.
    NettyReplication.Setup_Netty_Replication
    Isolate_Sink_In_Both_Directions    ${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    &{mapping} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    sink_node_indexes=@{EMPTY}    iterations=${5}
    ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member
    ...    member_index=${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    Verify_Config_Is_Not_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    session=${netty_sink_session_alias}
    ...    wait_time=5s
    Rejoin_Sink_In_Both_Directions    ${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    Verify_Config_Is_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    session=${netty_sink_session_alias}
    ...    iterations=${5}
    [Teardown]    Teardown_Isolation_Test

Change_Replication_Source
    [Documentation]    After changing replication source ODL to another ODL, sink should reflect datastore from newer source, forgeting changes from the old datastore.
    NettyReplication.Setup_Netty_Replication
    &{mapping_older} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify    ${CARPEOPLE_DEV_FOLDER}/people    iterations=${5}
    NettyReplication.Teardown_Netty_Replication
    # switch source node 1 -> 3
    NettyReplication.Setup_Netty_Replication
    ...    source_member_index=${ADDITIONAL_SOURCE_NODE_INDEX}
    ...    sink_members_indexes=${DEFAULT_NETTY_SINK_NODE_INDEXES}
    &{mapping_newer} =    BuiltIn.Create_Dictionary
    Put_Config_And_Verify
    ...    ${CARPEOPLE_DEV_FOLDER}/cars
    ...    source_node_index=${ADDITIONAL_SOURCE_NODE_INDEX}
    ...    iterations=${8}
    # check if data from old source was forgotten (removed)
    ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member
    ...    member_index=${DEFAULT_NETTY_SINK_NODE_INDEXES}[0]
    Verify_Config_Is_Not_Present
    ...    ${CARPEOPLE_DEV_FOLDER}/people
    ...    session=${netty_sink_session_alias}
    ...    removal=True


*** Keywords ***
Setup_suite
    [Documentation]    Open karaf connections to each ODL and deconfigure cluster to prevent interferance of shard replication with netty replication.
    KarafKeywords.Setup_Karaf_Keywords
    # deconfigure cluster
    ${members_index_list} =    List_Indices_Or_All
    FOR    ${cluster_member_index}    IN    @{members_index_list}
        ${member_ip_address} =    ClusterManagement.Resolve_Ip_Address_For_Member    ${cluster_member_index}
        # backup old cluster configuration files
        Run_Bash_Command_On_Member
        ...    command=pushd ${karaf_home} && tar -cvf /tmp/config_backup.tar ./configuration/initial/ && popd
        ...    member_index=${cluster_member_index}
        Run_Bash_Command_On_Member
        ...    command=pushd ${karaf_home} && ./bin/configure_cluster.sh 1 ${member_ip_address} && popd
        ...    member_index=${cluster_member_index}
    END

Setup_Test
    [Documentation]    Clear data and set loging.
    Clear_Data_On_All_Nodes_And_Restart
    SetupUtils.Setup_Test_With_Logging_And_Without_Fast_Failing

Teardown_Test
    [Documentation]    Close all netty replication connections and show linked bugs in case of failure.
    FOR    ${sink_member_index}    IN    @{ClusterManagement__member_index_list}
        NettyReplication.Close_Source_Connection    ${sink_member_index}
        NettyReplication.Close_Sink_Connection    ${sink_member_index}
    END
    SetupUtils.Teardown_Test_Show_Bugs_If_Test_Failed

Teardown_Isolation_Test
    [Documentation]    Tear down test when isolation is used. Additionally to traditional teardown resets iptables rules set during isolation.
    ClusterManagement.Flush_Iptables_From_List_Or_All
    FOR    ${member_index}    IN    @{ClusterManagement__member_index_list}
        ClusterManagement.Rejoin_Member_From_List_Or_All    ${member_index}
    END
    Teardown_Test

Isolate_Sink_In_Both_Directions
    [Documentation]    Drop traffic from the sink to all other members and from the source to the sink,
    ...    so that no replication data reaches the sink while it is isolated.
    [Arguments]    ${sink_member_index}    ${source_member_index}=${DEFAULT_NETTY_SOURCE_NODE_INDEX}
    ClusterManagement.Isolate_Member_From_List_Or_All    ${sink_member_index}
    ${source_ip} =    ClusterManagement.Resolve_Ip_Address_For_Member    ${source_member_index}
    ClusterManagement.Run_Bash_Command_On_Member
    ...    command=sudo /sbin/iptables -I INPUT -s ${source_ip} -j DROP
    ...    member_index=${sink_member_index}

Rejoin_Sink_In_Both_Directions
    [Documentation]    Remove the rules that isolate the sink, so that traffic flows again in both directions.
    [Arguments]    ${sink_member_index}    ${source_member_index}=${DEFAULT_NETTY_SOURCE_NODE_INDEX}
    ${source_ip} =    ClusterManagement.Resolve_Ip_Address_For_Member    ${source_member_index}
    ClusterManagement.Run_Bash_Command_On_Member
    ...    command=sudo /sbin/iptables -D INPUT -s ${source_ip} -j DROP
    ...    member_index=${sink_member_index}
    ClusterManagement.Rejoin_Member_From_List_Or_All    ${sink_member_index}

Clear_Data_On_All_Nodes_And_Restart
    [Documentation]    Clear data after stoping all members and then restart all members.
    ClusterManagement.Stop_Members_From_List_Or_All
    ClusterManagement.Clean_Journals_Data_And_Snapshots_On_List_Or_All
    ClusterManagement.Start_Members_From_List_Or_All

Put_Config_And_Verify
    [Documentation]    Request put config on netty replicate source and verify changes has been made on both source and sinks.
    [Arguments]    ${template_folder}    ${mapping}=&{EMPTY}    ${source_node_index}=${DEFAULT_NETTY_SOURCE_NODE_INDEX}    ${sink_node_indexes}=${DEFAULT_NETTY_SINK_NODE_INDEXES}
    ...    ${iterations}=${1}    ${iter_j_offset}=${0}
    ${netty_source_session_alias} =    Resolve_Http_Session_For_Member    member_index=${source_node_index}
    TemplatedRequests.Put_As_Json_Templated
    ...    ${template_folder}
    ...    session=${netty_source_session_alias}
    ...    iterations=${iterations}
    ...    iter_j_offset=${iter_j_offset}
    Verify_Config_Is_Present
    ...    template_folder=${template_folder}
    ...    mapping=${mapping}
    ...    session=${netty_source_session_alias}
    ...    iterations=${iterations}
    ...    iter_j_offset=${iter_j_offset}
    FOR    ${sink_node_index}    IN    @{sink_node_indexes}
        ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member    member_index=${sink_node_index}
        Verify_Config_Is_Present
        ...    template_folder=${template_folder}
        ...    mapping=${mapping}
        ...    session=${netty_sink_session_alias}
        ...    iterations=${iterations}
        ...    iter_j_offset=${iter_j_offset}
    END

Verify_Config_Is_Present
    [Documentation]    Verify config is present on target node datastore by using templated request.
    [Arguments]    ${template_folder}    ${session}    ${mapping}=&{EMPTY}    ${iterations}=${1}    ${iter_j_offset}=${0}
    ...    ${retries}=10x
    BuiltIn.Should_Not_Be_Empty    ${session}    Could not verify, session to node is not opened
    BuiltIn.Wait_Until_Keyword_Succeeds    ${retries}    3s    TemplatedRequests.Get_As_Json_Templated    ${template_folder}
    ...    mapping=${mapping}    verify=True    session=${session}    iterations=${iterations}
    ...    iter_j_offset=${iter_j_offset}    log_response=False

Delete_Config_And_Verify
    [Documentation]    Request delete config on netty replicate source and verify changes has been made on both source and sink.
    [Arguments]    ${template_folder}    ${mapping}=&{EMPTY}    ${source_node_index}=${DEFAULT_NETTY_SOURCE_NODE_INDEX}    ${sink_node_indexes}=${DEFAULT_NETTY_SINK_NODE_INDEXES}
    ...    ${iterations}=${1}
    ${netty_source_session_alias} =    Resolve_Http_Session_For_Member    member_index=${source_node_index}
    TemplatedRequests.Delete_Templated    ${template_folder}    session=${netty_source_session_alias}
    Verify_Config_Is_Not_Present
    ...    template_folder=${template_folder}
    ...    mapping=${mapping}
    ...    session=${netty_source_session_alias}
    ...    removal=True
    FOR    ${sink_node_index}    IN    @{sink_node_indexes}
        ${netty_sink_session_alias} =    Resolve_Http_Session_For_Member    member_index=${sink_node_index}
        Verify_Config_Is_Not_Present
        ...    template_folder=${template_folder}
        ...    mapping=${mapping}
        ...    session=${netty_sink_session_alias}
        ...    removal=True
    END

Verify_Config_Is_Not_Present
    [Documentation]    Verify config is not present on the target node datastore by using templated request. Should get return code 404 or 409.
    ...    removal - Retries until config is not present (for cases of cofig deletion when config migh be present at begining, but disapears later)
    ...    wait_time - Repeatedly checks for specific amount of time if config does not appear (for cases of config addition when config is not present, but might appear after some time)
    [Arguments]    ${template_folder}    ${session}    ${mapping}=&{EMPTY}    ${removal}=False    ${wait_time}=0s
    BuiltIn.Should_Not_Be_Empty    ${session}    Could not verify, session to node is not opened
    ${uri} =    TemplatedRequests.Resolve_Text_From_Template_Folder
    ...    folder=${template_folder}
    ...    base_name=location
    ...    extension=uri
    ...    mapping=${mapping}
    IF    ${removal}
        Until_Confg_Is_Removed    ${session}    ${uri}
    ELSE IF    "${wait_time}" != "0s"
        Config_Does_Not_Appear_During_Time    ${session}    ${uri}    ${wait_time}
    ELSE
        Utils.No_Content_From_URI    ${session}    ${uri}
    END

Until_Confg_Is_Removed
    [Documentation]    Retry until config is not avaibale
    [Arguments]    ${session}    ${uri}
    BuiltIn.Wait_Until_Keyword_Succeeds    10x    3s    Utils.No_Content_From_URI    ${session}    ${uri}

Config_Does_Not_Appear_During_Time
    [Documentation]    Repeatedly check if config does not appear during the wait time
    [Arguments]    ${session}    ${uri}    ${wait_time}
    WaitForFailure.Verify_Keyword_Does_Not_Fail_Within_Timeout
    ...    ${wait_time}
    ...    1s
    ...    Utils.No_Content_From_URI
    ...    ${session}
    ...    ${uri}
