# Swift Data with CloudKit for Family Todo Sharing

**Swift Data's CloudKit integration enables seamless private data sharing between family members, but requires careful model design and understanding of CloudKit's sharing architecture.** The key approach is storing data in the owner's private database within custom zones, then using CKShare records to grant family members access—all while ensuring models have default values and optional relationships for CloudKit compatibility. While the framework handles synchronization automatically, developers must navigate limitations around conflict resolution, schema constraints, and testing workflows.

Apple introduced Swift Data in iOS 17 as a modern persistence framework with built-in CloudKit support, significantly simplifying cloud sync compared to manual CloudKit implementation. For family todo list sharing specifically, the recommended pattern uses **private database zone-wide sharing** rather than the shared database directly, as shared databases serve as read-only windows into data that physically exists in the owner's private database. This architecture provides real-time collaboration across family members' devices while maintaining privacy and control.

## Swift Data model setup for CloudKit-compatible todo lists

Creating models that work with CloudKit requires adhering to strict property and relationship constraints. The fundamental requirement is that **all properties must have default values or be optional**, and **all relationships must be optional**—non-negotiable rules for CloudKit sync to function.

Here's a properly structured todo list model:

```swift
import SwiftData

@Model
final class TodoItem {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var isCompleted: Bool = false
    var createdDate: Date = Date()
    var completedDate: Date? = nil
    var dueDate: Date? = nil
    var priority: Int = 0
    
    // Relationships MUST be optional for CloudKit
    var category: TodoCategory? = nil
    var subtasks: [Subtask]? = []
    
    init(title: String, notes: String = "", priority: Int = 0, dueDate: Date? = nil) {
        self.title = title
        self.notes = notes
        self.priority = priority
        self.dueDate = dueDate
    }
}

@Model
final class TodoCategory {
    var id: UUID = UUID()
    var name: String = ""
    var colorHex: String = "#007AFF"
    
    @Relationship(inverse: \TodoItem.category)
    var items: [TodoItem]? = []
    
    init(name: String, colorHex: String = "#007AFF") {
        self.name = name
        self.colorHex = colorHex
    }
}

@Model
final class Subtask {
    var id: UUID = UUID()
    var title: String = ""
    var isCompleted: Bool = false
    var parent: TodoItem? = nil
    
    init(title: String) {
        self.title = title
    }
}
```

Additional constraints that developers frequently miss: **no unique constraints** are supported (`@Attribute(.unique)` will cause sync failures), and custom types must be serializable to CloudKit's supported types (String, Int, Double, Bool, Date, Data, UUID, and arrays/optionals of these).

The `@Model` macro transforms classes into observable, identifiable, persisted entities with automatic change tracking. When CloudKit is enabled, Swift Data uses `NSPersistentCloudKitContainer` under the hood to convert these models into CKRecords with the naming pattern `CD_ModelName`.

For enum properties, store the raw value rather than the enum itself:

```swift
@Model
final class Todo {
    var priority: Priority.RawValue = Priority.medium.rawValue
    
    var priorityEnum: Priority {
        get { Priority(rawValue: priority) ?? .medium }
        set { priority = newValue.rawValue }
    }
}

enum Priority: Int, Codable {
    case low = 0
    case medium = 1
    case high = 2
}
```

Use `@Transient` for computed properties that shouldn't persist:

```swift
@Model
final class TodoItem {
    var title: String = ""
    
    @Transient 
    var displayTitle: String {
        title.isEmpty ? "Untitled Task" : title
    }
}
```

## Configuring CloudKit for private database sharing

CloudKit organizes data into three database types within each container: **private** (user's personal data), **shared** (access windows to others' shared data), and **public** (app-wide data). For family todo list sharing, use the **private database with custom zones and CKShare records**—not the shared database directly.

The shared database is a common source of confusion. It doesn't store data—it provides read-only access to records that physically exist in the owner's private database. Your app reads from the shared database to access data others have shared with you, but all creation and sharing happens in the private database.

**Xcode configuration steps:**

1. Select your target → Signing & Capabilities
2. Add "iCloud" capability
3. Check "CloudKit" and create/select a container (e.g., `iCloud.com.yourcompany.todoapp`)
4. Add "Background Modes" capability
5. Check "Remote notifications" (critical for receiving sync notifications)
6. Add to Info.plist: `CKSharingSupported` = `YES`

**ModelContainer setup with explicit CloudKit configuration:**

```swift
import SwiftUI
import SwiftData

@main
struct FamilyTodoApp: App {
    let container: ModelContainer
    
    init() {
        let schema = Schema([
            TodoItem.self,
            TodoCategory.self,
            Subtask.self
        ])
        
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitContainerIdentifier: "iCloud.com.yourcompany.todoapp"
        )
        
        do {
            container = try ModelContainer(
                for: schema,
                configurations: [config]
            )
            
            // Set merge policy for conflict resolution
            container.mainContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(container)
    }
}
```

For apps with mixed local/synced data, use multiple configurations:

```swift
// Todo items with CloudKit sync
let syncedConfig = ModelConfiguration(
    schema: Schema([TodoItem.self, TodoCategory.self]),
    url: URL.documentsDirectory.appending(path: "synced.sqlite"),
    cloudKitContainerIdentifier: "iCloud.com.yourcompany.todoapp"
)

// User settings without CloudKit (local only)
let localConfig = ModelConfiguration(
    schema: Schema([UserSettings.self]),
    url: URL.documentsDirectory.appending(path: "local.sqlite")
)

container = try ModelContainer(
    for: fullSchema,
    configurations: [syncedConfig, localConfig]
)
```

**Critical configuration note:** Set the merge policy to `NSMergeByPropertyObjectTrumpMergePolicy` or `NSMergeByPropertyStoreTrumpMergePolicy`—the default `NSErrorMergePolicy` will cause sync failures. This policy determines how conflicts are resolved when multiple devices edit the same data.

## Implementing CloudKit sharing for family members

CloudKit sharing works at the iCloud account level, not through Apple's Family Sharing subscription feature. Any iCloud user can share with any other iCloud user—family relationship is not required. However, the typical use case is sharing between family members who trust each other with read-write access to shared lists.

**Zone-wide sharing vs hierarchical sharing:** CloudKit offers two sharing models. Hierarchical sharing uses parent-child record relationships where you share a root record and its children. Zone-wide sharing (iOS 15+) shares an entire custom zone containing all records. **For todo lists, zone-wide sharing is simpler and recommended**—create one custom zone per todo list, store all items in that zone, then share the entire zone.

Records must be in **custom zones**, not the default zone, to be shareable. The pattern is:

1. Owner creates custom zone in private database
2. Owner stores records in custom zone
3. Owner creates CKShare for the zone
4. Owner presents UICloudSharingController to send invitations
5. Participants receive share link via Messages/Mail/AirDrop
6. Participants accept share
7. Shared data appears in participants' shared database
8. All participants can read/write based on permissions

**Complete implementation example:**

```swift
import CloudKit
import SwiftData

class TodoSharingManager {
    private let container = CKContainer.default()
    private let privateDB: CKDatabase
    private let sharedDB: CKDatabase
    
    init() {
        self.privateDB = container.privateCloudDatabase
        self.sharedDB = container.sharedCloudDatabase
    }
    
    // Step 1: Create todo list in custom zone
    func createTodoList(name: String) async throws -> CKRecord {
        // Create custom zone with unique identifier
        let zoneName = "TodoListZone_\(UUID().uuidString)"
        let zone = CKRecordZone(zoneName: zoneName)
        _ = try await privateDB.modifyRecordZones(saving: [zone], deleting: [])
        
        // Create record in custom zone
        let recordID = CKRecord.ID(zoneID: zone.zoneID)
        let record = CKRecord(recordType: "TodoList", recordID: recordID)
        record["name"] = name as CKRecordValue
        record["createdDate"] = Date() as CKRecordValue
        
        return try await privateDB.save(record)
    }
    
    // Step 2: Create zone-wide share
    func createShare(forZone zoneID: CKRecordZone.ID, title: String) async throws -> CKShare {
        let share = CKShare(recordZoneID: zoneID)
        share[CKShare.SystemFieldKey.title] = title as CKRecordValue
        share.publicPermission = .none  // Only invited users, not anyone with link
        
        return try await privateDB.save(share)
    }
    
    // Step 3: Present sharing UI (call from SwiftUI view)
    func presentSharingController(
        share: CKShare,
        from viewController: UIViewController
    ) {
        let controller = UICloudSharingController(
            share: share,
            container: container
        )
        
        controller.availablePermissions = [
            .allowPrivate,    // Only invited people
            .allowReadWrite   // Can edit
        ]
        
        controller.delegate = viewController as? UICloudSharingControllerDelegate
        viewController.present(controller, animated: true)
    }
}
```

**SwiftUI wrapper for UICloudSharingController:**

```swift
import SwiftUI
import CloudKit

struct CloudSharingView: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer
    @Binding var isPresented: Bool
    
    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(
            share: share,
            container: container
        )
        
        controller.availablePermissions = [
            .allowPrivate,
            .allowReadWrite
        ]
        
        controller.delegate = context.coordinator
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UICloudSharingController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
    
    class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let parent: CloudSharingView
        
        init(parent: CloudSharingView) {
            self.parent = parent
        }
        
        func cloudSharingController(
            _ controller: UICloudSharingController,
            failedToSaveShareWithError error: Error
        ) {
            print("Failed to save share: \(error)")
        }
        
        func cloudSharingControllerDidSaveShare(_ controller: UICloudSharingController) {
            print("Share saved successfully")
            parent.isPresented = false
        }
        
        func cloudSharingControllerDidStopSharing(_ controller: UICloudSharingController) {
            print("Stopped sharing")
            parent.isPresented = false
        }
        
        func itemTitle(for controller: UICloudSharingController) -> String? {
            return "Family Todo List"
        }
    }
}
```

**Accepting shares (in SceneDelegate or AppDelegate):**

```swift
func windowScene(
    _ windowScene: UIWindowScene,
    userDidAcceptCloudKitShareWith metadata: CKShare.Metadata
) {
    Task {
        do {
            let container = CKContainer(identifier: metadata.containerIdentifier)
            try await container.accept(metadata)
            
            // Notify app to refresh and show shared content
            NotificationCenter.default.post(
                name: .init("ShareAccepted"),
                object: metadata
            )
        } catch {
            print("Error accepting share: \(error)")
        }
    }
}
```

UICloudSharingController handles the invitation delivery automatically—users can send via Messages, Mail, AirDrop, or copy the link. Recipients tap the link, iOS prompts them to accept, and the app receives the share metadata to process acceptance.

## Database types comparison and recommendations

Understanding the three CloudKit database types is fundamental to architecting your sharing strategy correctly.

**Private Database:**
- Stores user's personal data in their iCloud account
- Accessible only when user is signed in
- Data counts against user's personal iCloud storage quota (5GB free tier)
- Supports default zone and custom zones
- Custom zones enable sharing, atomic operations, and change tracking
- **This is where you store and share todo lists**

**Shared Database:**
- Contains "windows" or references to records from other users' private databases
- Automatically populated when accepting share invitations
- You query this database to find data others have shared with you
- You don't write to this database—modifications go to the original private database records
- The same record accessed by owner appears in private database; accessed by participant appears in shared database
- Different zone IDs between owner and participant views

**Public Database:**
- App-wide data accessible to all users
- Users can read even without iCloud sign-in
- Writing requires authentication
- Storage counts against app's quota, not user's
- No custom zones (default zone only)
- Cannot be shared (already public)
- Not supported by Swift Data directly

**For family todo sharing, the answer is clear: use private database with zone-wide sharing.** Each family member stores their owned lists in their private database. When sharing, they create CKShare records that grant other family members access. Participants query both their private database (for lists they own) and shared database (for lists others shared with them).

**Implementation pattern for querying both databases:**

```swift
class TodoListRepository {
    private let privateDB = CKContainer.default().privateCloudDatabase
    private let sharedDB = CKContainer.default().sharedCloudDatabase
    
    func fetchAllAccessibleLists() async throws -> [TodoList] {
        async let ownedLists = fetchOwnedLists()
        async let sharedLists = fetchSharedLists()
        
        let owned = try await ownedLists
        let shared = try await sharedLists
        
        return owned + shared
    }
    
    private func fetchOwnedLists() async throws -> [TodoList] {
        let query = CKQuery(
            recordType: "TodoList",
            predicate: NSPredicate(value: true)
        )
        
        let results = try await privateDB.records(matching: query)
        return results.matchResults.compactMap { _, result in
            if case .success(let record) = result {
                return TodoList(from: record, isOwned: true)
            }
            return nil
        }
    }
    
    private func fetchSharedLists() async throws -> [TodoList] {
        let zones = try await sharedDB.allRecordZones()
        var lists: [TodoList] = []
        
        for zone in zones {
            let query = CKQuery(
                recordType: "TodoList",
                predicate: NSPredicate(value: true)
            )
            
            let results = try await sharedDB.records(
                matching: query,
                inZoneWith: zone.zoneID
            )
            
            lists.append(contentsOf: results.matchResults.compactMap { _, result in
                if case .success(let record) = result {
                    return TodoList(from: record, isOwned: false)
                }
                return nil
            })
        }
        
        return lists
    }
}
```

**Why not use the shared database for storage?** Because it's read-only from the app's perspective. You cannot create records directly in the shared database—CloudKit populates it automatically when users accept shares. The data physically exists in the owner's private database; the shared database provides access portals to that data.

## Swift Data and CloudKit integration code examples

Swift Data handles CloudKit synchronization automatically once configured. When you call `modelContext.save()`, the framework converts Swift Data models to CKRecords, uploads changes to CloudKit, and sends remote notifications to other devices. Incoming changes are downloaded, merged, and reflected in your SwiftUI views through `@Query`.

**Basic CRUD operations with automatic sync:**

```swift
import SwiftUI
import SwiftData

struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdDate, order: .reverse) 
    private var todos: [TodoItem]
    
    @State private var showingAddSheet = false
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(todos) { todo in
                    TodoRow(todo: todo)
                }
                .onDelete(perform: deleteTodos)
            }
            .navigationTitle("Todos")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add") {
                        showingAddSheet = true
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddTodoView()
            }
        }
    }
    
    private func deleteTodos(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(todos[index])
        }
        // Deletion automatically syncs to CloudKit
        // No explicit save needed for @Query-bound contexts
    }
}

struct TodoRow: View {
    @Bindable var todo: TodoItem
    
    var body: some View {
        HStack {
            Button {
                todo.isCompleted.toggle()
                todo.completedDate = todo.isCompleted ? Date() : nil
                // Changes automatically sync via @Bindable
            } label: {
                Image(systemName: todo.isCompleted ? 
                      "checkmark.circle.fill" : "circle")
                    .foregroundStyle(todo.isCompleted ? .green : .gray)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading) {
                Text(todo.title)
                    .strikethrough(todo.isCompleted)
                if !todo.notes.isEmpty {
                    Text(todo.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct AddTodoView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var notes = ""
    @State private var priority = 1
    
    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                TextField("Notes", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                Picker("Priority", selection: $priority) {
                    Text("Low").tag(0)
                    Text("Medium").tag(1)
                    Text("High").tag(2)
                }
            }
            .navigationTitle("New Todo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addTodo()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }
    
    private func addTodo() {
        let todo = TodoItem(
            title: title,
            notes: notes,
            priority: priority
        )
        modelContext.insert(todo)
        try? modelContext.save()  // Explicit save triggers immediate CloudKit sync
        dismiss()
    }
}
```

**Service layer pattern for reusable operations:**

```swift
import SwiftData

class TodoService {
    private let modelContext: ModelContext
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }
    
    func createTodo(
        title: String,
        notes: String = "",
        priority: Int = 1,
        dueDate: Date? = nil
    ) throws {
        let todo = TodoItem(
            title: title,
            notes: notes,
            priority: priority,
            dueDate: dueDate
        )
        modelContext.insert(todo)
        try modelContext.save()
    }
    
    func fetchTodos(
        filter: String? = nil,
        showCompleted: Bool = true
    ) throws -> [TodoItem] {
        var descriptor = FetchDescriptor<TodoItem>(
            sortBy: [SortDescriptor(\.createdDate, order: .reverse)]
        )
        
        if let filter = filter, !filter.isEmpty {
            descriptor.predicate = #Predicate { todo in
                todo.title.contains(filter)
            }
        }
        
        if !showCompleted {
            let existingPredicate = descriptor.predicate
            descriptor.predicate = #Predicate { todo in
                todo.isCompleted == false
            }
        }
        
        return try modelContext.fetch(descriptor)
    }
    
    func updateTodo(
        _ todo: TodoItem,
        title: String? = nil,
        isCompleted: Bool? = nil
    ) throws {
        if let title = title {
            todo.title = title
        }
        if let isCompleted = isCompleted {
            todo.isCompleted = isCompleted
            todo.completedDate = isCompleted ? Date() : nil
        }
        try modelContext.save()
    }
    
    func deleteTodo(_ todo: TodoItem) throws {
        modelContext.delete(todo)
        try modelContext.save()
    }
    
    func deleteAllCompleted() throws {
        try modelContext.delete(model: TodoItem.self, where: #Predicate { todo in
            todo.isCompleted == true
        })
    }
}
```

**Handling real-time CloudKit updates:** Swift Data's `@Query` doesn't automatically refresh when CloudKit imports data on initial app launch. To ensure UI updates when remote changes arrive, listen for CloudKit notifications:

```swift
import SwiftUI
import SwiftData
import CoreData

struct TodoListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TodoItem.createdDate, order: .reverse) 
    private var todos: [TodoItem]
    
    var body: some View {
        List(todos) { todo in
            TodoRow(todo: todo)
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSPersistentCloudKitContainer.eventChangedNotification
            )
        ) { notification in
            handleCloudKitSync(notification)
        }
    }
    
    private func handleCloudKitSync(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let event = userInfo[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] 
                as? NSPersistentCloudKitContainer.Event else {
            return
        }
        
        // Only trigger refresh on completed imports
        if event.endDate != nil && event.type == .import {
            Task { @MainActor in
                // Trigger manual fetch to refresh @Query
                let descriptor = FetchDescriptor<TodoItem>(
                    sortBy: [SortDescriptor(\.createdDate, order: .reverse)]
                )
                _ = try? context.fetch(descriptor)
            }
        }
    }
}
```

The ModelContext automatically batches and optimizes saves. For maximum efficiency, only save when necessary:

```swift
extension ModelContext {
    func saveIfNeeded() {
        guard hasChanges else { return }
        try? save()
    }
}
```

## Managing sharing permissions and invitations

CloudKit sharing uses a permission model with distinct roles: **owner** (created and controls the share), **privateUser** (invited participant), and **publicUser** (anyone with link if public access enabled). For family todo sharing, use private sharing where only explicitly invited users can access.

**Permission levels:**

- **CKShare.ParticipantPermission.none**: No access
- **CKShare.ParticipantPermission.readOnly**: Can view but not modify
- **CKShare.ParticipantPermission.readWrite**: Can view and modify

Set permissions on the share itself (for public/anyone with link access) and on individual participants (for invited users):

```swift
func configureSharingPermissions(share: CKShare) async throws {
    // Public permission: controls "anyone with link" access
    share.publicPermission = .none  // Only invited users (recommended for family)
    // share.publicPermission = .readOnly  // Anyone with link can view
    
    // For UICloudSharingController, specify available permission options
    let controller = UICloudSharingController(share: share, container: container)
    controller.availablePermissions = [
        .allowPrivate,     // Allow "Only invited people" option
        .allowReadWrite    // Allow "Can Edit" permission
        // Don't include .allowPublic to prevent "Anyone with link" option
        // Don't include .allowReadOnly to prevent "View Only" option
    ]
}
```

**Adding participants programmatically** (for custom sharing UI):

```swift
class SharingManager {
    private let container = CKContainer.default()
    
    func addParticipant(
        email: String,
        to share: CKShare,
        permission: CKShare.ParticipantPermission
    ) async throws {
        // Look up participant by email
        let participant = try await container.shareParticipant(
            forEmailAddress: email
        )
        
        // Configure permission
        participant.permission = permission  // .readWrite or .readOnly
        participant.role = .privateUser
        
        // Add to share
        share.addParticipant(participant)
        
        // Save modified share
        try await container.privateCloudDatabase.save(share)
    }
    
    func removeParticipant(
        _ participant: CKShare.Participant,
        from share: CKShare
    ) async throws {
        share.removeParticipant(participant)
        try await container.privateCloudDatabase.save(share)
    }
    
    func updateParticipantPermission(
        _ participant: CKShare.Participant,
        in share: CKShare,
        to permission: CKShare.ParticipantPermission
    ) async throws {
        participant.permission = permission
        try await container.privateCloudDatabase.save(share)
    }
}
```

**Checking permissions before operations:**

```swift
func canEdit(object: NSManagedObject, container: NSPersistentCloudKitContainer) -> Bool {
    return container.canUpdateRecord(forManagedObjectWith: object.objectID)
}

func canDelete(object: NSManagedObject, container: NSPersistentCloudKitContainer) -> Bool {
    return container.canDeleteRecord(forManagedObjectWith: object.objectID)
}
```

**UI indicators for shared status:**

```swift
struct TodoListRow: View {
    let todoList: TodoList
    @ObservedObject var sharingProvider: SharingProvider
    
    var body: some View {
        HStack {
            if sharingProvider.isShared(todoList) {
                Image(systemName: sharingProvider.isOwner(todoList) ? 
                      "person.2.fill" : "person.crop.circle.badge.checkmark")
                    .foregroundColor(.blue)
            }
            
            Text(todoList.name)
            
            Spacer()
            
            if let participants = sharingProvider.participants(for: todoList) {
                Text("\(participants.count) members")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}
```

**Invitation discovery and acceptance:** Family members discover shared lists through the share links sent via Messages, Mail, or AirDrop. When they tap the link, iOS automatically prompts them to accept. After acceptance, set up subscriptions to receive real-time updates:

```swift
func setupSharedDatabaseSubscription() async throws {
    let subscription = CKDatabaseSubscription(subscriptionID: "shared-changes")
    
    let notificationInfo = CKSubscription.NotificationInfo()
    notificationInfo.shouldSendContentAvailable = true
    subscription.notificationInfo = notificationInfo
    
    try await CKContainer.default().sharedCloudDatabase.save(subscription)
}

func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler: @escaping (UIBackgroundFetchResult) -> Void
) {
    let notification = CKNotification(fromRemoteNotificationDictionary: userInfo)
    
    if notification.notificationType == .database {
        Task {
            try? await fetchSharedChanges()
            fetchCompletionHandler(.newData)
        }
    }
}
```

Participants can remove themselves from shares through UICloudSharingController, but only the owner can add/remove others or stop sharing entirely.

## Conflict resolution strategies for concurrent edits

When multiple family members edit the same todo item simultaneously, conflicts arise because each device maintains a local copy that may diverge before syncing. Swift Data (built on NSPersistentCloudKitContainer) implements automatic conflict resolution using a **"last writer wins" merge policy by property**. This is conflict resolution, not collaboration—it keeps the object graph consistent rather than enabling true concurrent editing.

**Setting the merge policy:**

```swift
let container = try ModelContainer(
    for: TodoItem.self,
    configurations: ModelConfiguration(
        cloudKitContainerIdentifier: "iCloud.com.yourcompany.todoapp"
    )
)

// Set merge policy on main context
container.mainContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
// Or: NSMergeByPropertyStoreTrumpMergePolicy
```

**Available merge policies:**

- **NSErrorMergePolicy** (default): Throws errors on conflicts—unsuitable for CloudKit
- **NSMergeByPropertyObjectTrumpMergePolicy**: In-memory changes win for modified properties
- **NSMergeByPropertyStoreTrumpMergePolicy**: Store changes win for modified properties  
- **NSOverwriteMergePolicy**: Forces all in-memory changes to store
- **NSRollbackMergePolicy**: Discards all in-memory changes

For family sharing, **NSMergeByPropertyObjectTrumpMergePolicy** generally works well, as it preserves the most recent user action while resolving conflicts automatically.

**Design data models to minimize conflicts:** Instead of flat properties that collide, use relationships to enable concurrent contributions:

```swift
// ❌ AVOID: Single flat property
@Model
class Todo {
    var title: String = ""
    var notes: String = ""  // Multiple edits will conflict
}

// ✅ PREFER: Granular components with relationships
@Model
class Todo {
    var title: String = ""
    @Relationship(deleteRule: .cascade) var noteEntries: [NoteEntry]? = []
}

@Model
class NoteEntry {
    var content: String = ""
    var timestamp: Date = Date()
    var authorDeviceId: String = ""
    var parent: NoteEntry? = nil  // For causal ordering
}
```

This pattern implements eventual consistency—multiple devices can contribute without conflicts. Entries are ordered by timestamp or parent relationships, allowing all contributions to coexist.

**Edit count strategy for simple cases:**

```swift
@Model
class TodoItem {
    var title: String = ""
    var editCount: Int = 0
    var lastModified: Date = Date()
    
    func updateTitle(_ newTitle: String) {
        self.title = newTitle
        self.editCount += 1
        self.lastModified = Date()
    }
}
```

In conflict resolution, the record with higher edit count or more recent timestamp wins.

**Custom merge policy for sophisticated scenarios:**

```swift
class CustomTodoMergePolicy: NSMergePolicy {
    override func resolve(optimisticLockingConflicts list: [NSMergeConflict]) throws {
        for conflict in list {
            guard let sourceObject = conflict.sourceObject else { continue }
            
            // Custom logic: For "notes" field, concatenate instead of overwrite
            if let entityName = sourceObject.entity.name,
               entityName == "TodoItem" {
                
                if let sourceNotes = sourceObject.value(forKey: "notes") as? String,
                   let persistedNotes = conflict.persistedSnapshot?["notes"] as? String,
                   sourceNotes != persistedNotes {
                    
                    let mergedNotes = """
                        \(persistedNotes)
                        ---
                        \(sourceNotes)
                        """
                    sourceObject.setValue(mergedNotes, forKey: "notes")
                }
            }
        }
        
        try super.resolve(optimisticLockingConflicts: list)
    }
}

container.mainContext.mergePolicy = CustomTodoMergePolicy(
    merge: .mergeByPropertyObjectTrumpPolicyType
)
```

**Conflict-Free Replicated Data Types (CRDTs):** For sophisticated collaboration like Google Docs-style editing, implement CRDT patterns by breaking content into atomic contributions with parent relationships for causal ordering. This is complex but enables true concurrent editing without conflicts.

**Critical: Avoid update loops.** Never trigger saves in response to CloudKit import events, as this creates infinite sync loops between devices.

## Testing CloudKit sharing during development

Testing CloudKit sharing requires understanding two environments and working with multiple accounts on physical devices.

**Development vs Production environments:**

- **Development**: Used during Xcode development, schema auto-updates, can reset anytime without affecting production
- **Production**: Used by App Store and TestFlight builds, schema must be manually deployed, cannot be reset

**Critical configuration:** TestFlight and App Store builds cannot use Development environment. To test Production during development, add to entitlements:

```xml
<key>com.apple.developer.icloud-container-environment</key>
<string>Production</string>
```

**Deploying schema to Production:**

1. Open CloudKit Console (icloud.developer.apple.com/dashboard)
2. Navigate to your container
3. Go to Schema → Development
4. Click "Deploy to Production"
5. Confirm deployment

Once deployed, Production schema can only be modified additively—you can add fields and record types but cannot delete or rename them.

**Testing with multiple accounts:**

You need at least two physical devices with different Apple IDs:

1. Create sandbox tester accounts in App Store Connect → Users and Roles
2. Sign Device 1 into Test Account A
3. Sign Device 2 into Test Account B
4. Run app on both devices
5. Device 1: Create todo list and share
6. Device 2: Accept share invitation
7. Verify data syncs bidirectionally

**You do NOT need a Family Sharing subscription** to test CloudKit sharing. CloudKit sharing works between any iCloud accounts—it's independent of Apple's Family Sharing subscription service.

**CloudKit Console debugging:**

The CloudKit Console's "Act As iCloud Account" feature (introduced at WWDC 2022) lets you view data for specific test accounts:

1. Open CloudKit Console
2. Select Production or Development environment
3. Click "Act As iCloud Account…" in bottom left
4. Enter test user's Apple ID
5. Browse that user's private database data

**cktool for automated testing:**

The command-line utility automates container setup for integration tests:

```bash
# Save authentication tokens
xcrun cktool save-token --type management
xcrun cktool save-token --type user

# Export schema
xcrun cktool export-schema \
  --team-id XYZ1234567 \
  --container-id iCloud.com.yourcompany.todoapp \
  --environment development \
  --output-file schema.ckdb

# Reset container (development only)
xcrun cktool reset-schema \
  --team-id XYZ1234567 \
  --container-id iCloud.com.yourcompany.todoapp

# Import schema
xcrun cktool import-schema \
  --team-id XYZ1234567 \
  --container-id iCloud.com.yourcompany.todoapp \
  --environment development \
  --file schema.ckdb

# Create test data
xcrun cktool create-record \
  --team-id XYZ1234567 \
  --container-id iCloud.com.yourcompany.todoapp \
  --environment development \
  --database-type private \
  --record-type TodoItem \
  --fields-json '{"title": {"type": "stringType", "value": "Test Todo"}}'
```

Add these as pre-action scripts in your Xcode test scheme to reset containers and load known test data before each test run.

**Testing best practices:**

- Always test on physical devices—simulators are unreliable for CloudKit sync and push notifications
- Test both Development and Production environments before release
- Test with iCloud account signed out to handle .noAccount status
- Test network failures by enabling airplane mode
- Test permission changes (read-only to read-write)
- Test accepting and rejecting share invitations
- Test with full iCloud storage to handle .quotaExceeded errors

**Common testing issue:** Data appears on second launch only, not first. This is a known Swift Data bug where background CloudKit imports don't merge properly on initial launch. Workaround by listening for `NSPersistentStoreRemoteChange` notifications and manually refreshing.

## Limitations and considerations for Swift Data with CloudKit

Swift Data's CloudKit integration has several critical limitations that affect architecture decisions.

**Model constraints (hard requirements):**

1. **All properties must have default values or be optional**
   ```swift
   // ❌ WILL NOT WORK
   @Model class Todo { var title: String }
   
   // ✅ CORRECT
   @Model class Todo { var title: String = "" }
   @Model class Todo { var title: String? }
   ```

2. **All relationships must be optional**
   ```swift
   // ❌ WILL NOT WORK
   @Model class Todo { @Relationship var category: Category }
   
   // ✅ CORRECT  
   @Model class Todo { @Relationship var category: Category? }
   ```

3. **No unique constraints**: `@Attribute(.unique)` is not supported with CloudKit

4. **Custom zones required for sharing**: Default zone doesn't support sharing

**Swift Data specific limitations:**

- **No direct merge policy API**: Must access underlying Core Data context
- **No manual sync control**: Swift Data manages sync timing automatically
- **Limited to private database**: No public or shared database direct access (though you can query shared via CloudKit APIs)
- **No Core Data model versioning**: Schema changes must be additive only
- **First launch data issue**: Fresh installs may not show synced data until second launch

**CloudKit general limitations:**

**Record size:**
- Maximum 1 MB per record
- Large strings/data automatically externalized as CKAssets (above ~750 KB)

**Rate limits:**
- Private database: 40 requests/second per user
- Public database: 400 requests/second total
- Exceeding limits results in `requestRateLimited` or `serviceUnavailable` errors

**Storage quotas:**
- Private database counts against user's personal iCloud storage (5 GB free)
- Common error: `quotaExceeded` when user's iCloud is full
- Public database: 5 GB asset storage, 50 MB database storage (scales with active users)

**Schema evolution:**
- Development: Can add/remove freely
- Production: Can only ADD fields and record types, cannot delete or rename
- Older app versions must continue working with new schema

**Query limitations:**
- Complex predicates may not be supported
- Maximum 400 records per query operation
- Must implement pagination for large result sets

**Sync timing:**
- No guaranteed sync timing—iOS decides based on network, battery, resources
- Background sync may be delayed hours on resource-constrained devices
- Error 134419 "Too much work to do" indicates system throttling

**Configuration gotchas:**

1. **Missing merge policy**: Default `NSErrorMergePolicy` causes sync failures—must explicitly set to object trump or store trump policy

2. **Forgetting Background Modes**: Must enable "Remote notifications" or app won't receive sync notifications when backgrounded

3. **Production vs Development confusion**: Data doesn't transfer between environments; TestFlight builds use Production automatically

4. **Not checking iCloud status**: Handle `.noAccount`, `.restricted`, `.couldNotDetermine` states gracefully

**Performance considerations:**

- **Initial sync takes minutes**: Fresh install must download entire database—can take 5-10+ minutes with large datasets
- **Background sync uses low priority**: `.utility` QoS means lower priority than user-initiated tasks
- **Persistent history tracking**: Enable for change detection, but don't delete transactions (can trigger complete re-download)

**Apple Watch specific:**
- Extremely resource constrained
- Sync often fails with error 134419  
- May only sync when on charger
- Hybrid approach recommended: use Watch Connectivity for critical updates

**Debugging recommendations:**

- Monitor Xcode console for "CloudKit" or "NSPersistentCloudKitContainer" logs
- Use CloudKit Console Telemetry tab to monitor request rates and quotas
- Set up alerts for error rate thresholds
- Test on real devices exclusively

## Authentication and access control patterns

CloudKit handles authentication automatically through the user's iCloud account—apps don't implement login/logout flows. Users are authenticated via their Apple ID, and CloudKit uses secure tokens internally.

**Checking iCloud status:**

```swift
import CloudKit

func checkCloudKitStatus() async throws -> Bool {
    let container = CKContainer.default()
    let status = try await container.accountStatus()
    
    switch status {
    case .available:
        return true
    case .noAccount:
        showError("Please sign in to iCloud in Settings")
        return false
    case .restricted:
        showError("iCloud access is restricted (parental controls)")
        return false
    case .couldNotDetermine:
        showError("Could not determine iCloud status")
        return false
    case .temporarilyUnavailable:
        // iOS bug - often resolves itself
        return false
    @unknown default:
        return false
    }
}
```

Call this on app launch and handle each state appropriately. The `.noAccount` state means the user isn't signed in to iCloud on their device.

**Getting current user identity:**

```swift
func fetchCurrentUser() async throws -> CKRecord {
    let userRecordID = try await CKContainer.default().userRecordID()
    let record = try await CKContainer.default().publicCloudDatabase.record(
        for: userRecordID
    )
    return record
}
```

**Privacy model:** Apps cannot directly access user email addresses or phone numbers. CloudKit identifies users through stable, unique User IDs that persist across devices but are opaque to the app. When looking up participants for sharing, CloudKit returns `CKShare.Participant` objects without exposing raw contact information.

**Access control hierarchy:**

1. **Owner**: Full control over shared data, can add/remove participants, change permissions, stop sharing
2. **Participants**: Access based on assigned permissions (read-only or read-write)
3. **Non-participants**: No access (when `publicPermission = .none`)

**Checking current user's role:**

```swift
func checkUserRole(for share: CKShare) async throws -> CKShare.ParticipantRole {
    let currentUser = try await CKContainer.default().fetchUserRecordID()
    
    if share.owner.userIdentity.userRecordID == currentUser {
        return .owner
    }
    
    for participant in share.participants {
        if participant.userIdentity.userRecordID == currentUser {
            return participant.role
        }
    }
    
    return .unknown  // User not part of this share
}
```

**Permission-based UI:**

```swift
struct TodoEditView: View {
    let todo: TodoItem
    let canEdit: Bool
    
    var body: some View {
        Form {
            if canEdit {
                TextField("Title", text: $todo.title)
                TextField("Notes", text: $todo.notes)
            } else {
                Text(todo.title)
                Text(todo.notes)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(canEdit ? "Edit Todo" : "View Todo")
        .toolbar {
            if canEdit {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        // Save changes
                    }
                }
            }
        }
    }
}
```

**Security considerations:**

- All CloudKit traffic is encrypted in transit
- Data at rest is encrypted in user's iCloud account
- Apple cannot access user data (end-to-end encrypted for private database)
- Sharing uses secure tokens, not raw user identifiers
- Participants can only see data explicitly shared with them, not owner's other private data

CloudKit's authentication model is seamless for users—they never log in to your app specifically, just to their Apple ID. This provides strong security while maintaining excellent user experience.

## Best practices summary and recommendations

**For production family todo list apps:**

**Model design:**
- Add default values to all non-optional properties
- Make all relationships optional
- Remove unique constraints when enabling CloudKit
- Design granular models with relationships to minimize conflicts
- Use edit counts or timestamps for simple conflict detection

**CloudKit architecture:**
- Use private database with custom zones for shareable lists
- Implement zone-wide sharing (simpler than hierarchical)
- Query both private and shared databases to display all accessible lists
- Set merge policy to `NSMergeByPropertyObjectTrumpMergePolicy`
- Enable Background Modes → Remote notifications

**Sharing implementation:**
- Use `UICloudSharingController` for user-friendly sharing UI
- Set `share.publicPermission = .none` for family-only access
- Offer read-write permissions for collaborative editing
- Handle share acceptance in SceneDelegate/AppDelegate
- Set up database subscriptions for real-time updates

**Error handling:**
- Check iCloud account status on launch
- Handle `.noAccount`, `.quotaExceeded`, `.networkFailure` gracefully
- Implement exponential backoff for retries
- Monitor CloudKit event notifications for sync errors

**Testing strategy:**
- Deploy schema to Production before TestFlight
- Test with multiple physical devices (not simulators)
- Use sandbox tester accounts
- Test all permission levels
- Test network failure scenarios
- Verify initial sync completes successfully

**Performance optimization:**
- Only save when context has changes
- Avoid excessive saves that trigger unnecessary sync
- Don't use batch operations (bypass managed object context)
- Implement pagination for large queries
- Monitor CloudKit Console telemetry for rate limits

**Debugging:**
- Filter Xcode console for "CloudKit" logs
- Use CloudKit Console's "Act As iCloud Account" feature
- Monitor Telemetry tab for quota usage
- Watch for error 134419 (system throttling) on constrained devices

This architecture provides seamless collaboration between family members with real-time sync, privacy protection, no backend infrastructure, and native Apple ecosystem integration. The key to success is understanding CloudKit's sharing model (private database with zone-wide shares), adhering to Swift Data's model constraints, and thoroughly testing with multiple accounts on physical devices.